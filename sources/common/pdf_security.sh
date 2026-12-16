# Passwords and permissions of PDF files (see the command "security"). How protected input files are opened is
# described in pdf_protection.sh.

# The permissions of pdfmt
declare -gra PDF_PERMISSIONS=(print copy modify annotate form assemble)

# Result of _pdf_security_read_new_passwords (an empty user password: the file opens without a password)
PDF_NEW_OWNER_PASSWORD=""
PDF_NEW_USER_PASSWORD=""

#######################################################################################################################
# Asserts that the given value is a valid list of permissions: "all", "none" or a comma-separated list of the
# permissions in PDF_PERMISSIONS.
#
# Arguments:
#   $1: The permissions
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_security_assert_permissions()
{
    local -r permissions="${1:-}"

    [[ "${permissions}" == "all" || "${permissions}" == "none" ]] && return 0

    local -r names="$(IFS='|'; echo "${PDF_PERMISSIONS[*]}")"
    if [[ ! "${permissions}" =~ ^(${names})(,(${names}))*$ ]]; then
        _log_error "Invalid permissions '${permissions}'. Allowed are all, none or a comma-separated list of: ${PDF_PERMISSIONS[*]}"
        return 1
    fi
}

#######################################################################################################################
# Reads one new password from a file (option) or an environment variable and prints it. Nothing is printed if neither
# is given.
#
# Arguments:
#   $1: "owner" or "user"
# Outputs:
#   - The password
#   - Outputs a message to STDERR if a password was given, but can not be used
# Returns:
#   0 on success (also without a password), 1 on failure
#######################################################################################################################
function _pdf_security_read_new_password()
{
    local -r kind="${1}"
    local -r option="${kind}-password-file"
    local -r variable="PDFMT_${kind^^}_PASSWORD"

    local password=""
    if _option_is_set "${option}"; then
        local -r file="$(_option_get "${option}")"
        if [[ -z "${file}" || -d "${file}" || ! -r "${file}" ]]; then
            _log_error "The password file can not be read: ${file}"
            return 1
        fi

        IFS= read -r password < "${file}" || true
        password="${password%$'\r'}"
        if [[ -z "${password}" ]]; then
            _log_error "The password file is empty: ${file}"
            return 1
        fi

    elif [[ -n "${!variable+x}" ]]; then
        # an empty variable is most likely a mistake in a script; it must not create a file without password
        password="${!variable}"
        if [[ -z "${password}" ]]; then
            _log_error "The environment variable ${variable} is set, but empty"
            return 1
        fi
    fi

    printf '%s\n' "${password}"
}

#######################################################################################################################
# Asks the user for a new password, twice to catch typos, and prints it.
#
# Arguments:
#   $1: Text of the prompt, e.g. "New owner password"
# Outputs:
#   - The password (empty if nothing was entered)
#   - Outputs a message to STDERR if the two entries differ
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_security_ask_new_password()
{
    local -r label="${1}"
    local password="" repeated=""

    password="$(_pdf_password_prompt_text "${label}: ")" || return 1
    if [[ -n "${password}" ]]; then
        repeated="$(_pdf_password_prompt_text "Repeat: ")" || return 1
        if [[ "${password}" != "${repeated}" ]]; then
            _log_error "The passwords do not match. Nothing has been written."
            return 1
        fi
    fi

    printf '%s\n' "${password}"
}

#######################################################################################################################
# Determines the new passwords of a file and stores them in PDF_NEW_OWNER_PASSWORD and PDF_NEW_USER_PASSWORD. They are
# asked for with the option --ask, otherwise they are read from files or environment variables.
#
# Outputs:
#   Outputs a message to STDERR if there are no usable passwords
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_security_read_new_passwords()
{
    PDF_NEW_OWNER_PASSWORD=""
    PDF_NEW_USER_PASSWORD=""

    if _option_is_set ask; then
        if _option_is_set owner-password-file || _option_is_set user-password-file \
            || [[ -n "${PDFMT_OWNER_PASSWORD+x}" || -n "${PDFMT_USER_PASSWORD+x}" ]]; then
            _log_error "--ask can not be combined with password files or the variables PDFMT_OWNER_PASSWORD and PDFMT_USER_PASSWORD"
            return 1
        fi
        if ! _pdf_password_can_prompt; then
            _log_error "--ask needs a terminal"
            return 1
        fi

        PDF_NEW_OWNER_PASSWORD="$(_pdf_security_ask_new_password "New owner password")" || return 1
    else
        PDF_NEW_OWNER_PASSWORD="$(_pdf_security_read_new_password owner)" || return 1
    fi

    if [[ -z "${PDF_NEW_OWNER_PASSWORD}" ]]; then
        _log_error "No owner password given. Set one with --ask, --owner-password-file=<file> or the environment variable PDFMT_OWNER_PASSWORD"
        return 1
    fi

    if _option_is_set ask; then
        PDF_NEW_USER_PASSWORD="$(_pdf_security_ask_new_password "New user password to open the file (empty: none)")" || return 1
    else
        PDF_NEW_USER_PASSWORD="$(_pdf_security_read_new_password user)" || return 1
    fi

    if [[ "${PDF_NEW_USER_PASSWORD}" == "${PDF_NEW_OWNER_PASSWORD}" ]]; then
        _log_error "The user password and the owner password have to differ, otherwise everyone who can open the file can change its permissions"
        return 1
    fi
}

#######################################################################################################################
# Writes an AES-256 encrypted copy of a plain PDF file with the passwords PDF_NEW_OWNER_PASSWORD and
# PDF_NEW_USER_PASSWORD. The work directory has to exist.
#
# The passwords are passed to jq in the environment and to qpdf in a job file, so they are never arguments of a program.
# Screen readers are always allowed to read the document (permission "accessibility").
#
# Arguments:
#   $1: Plain input file
#   $2: Output file
#   $3: Permissions, see _pdf_security_assert_permissions
# Outputs:
#   Outputs a message to STDERR on failure
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_security_encrypt()
{
    local -r input_file="${1}"
    local -r output_file="${2}"
    local permissions="${3}"

    case "${permissions}" in
        all)  permissions="$(IFS=,; echo "${PDF_PERMISSIONS[*]}")" ;;
        none) permissions="" ;;
    esac

    local -r job_file="${PDF_WORK_DIR}/job.json"
    local -r protected_file="${PDF_WORK_DIR}/protected.pdf"

    if ! ( umask 022
        PDFMT_JOB_USER="${PDF_NEW_USER_PASSWORD}" PDFMT_JOB_OWNER="${PDF_NEW_OWNER_PASSWORD}" \
        PDFMT_JOB_INPUT="${input_file}" PDFMT_JOB_OUTPUT="${protected_file}" PDFMT_JOB_ALLOWED="${permissions}" \
        jq -n '
            (env.PDFMT_JOB_ALLOWED | split(",")) as $allowed
            | def flag($name): if ($allowed | index($name)) then "y" else "n" end;
            {
                inputFile: env.PDFMT_JOB_INPUT,
                outputFile: env.PDFMT_JOB_OUTPUT,
                encrypt: {
                    userPassword: env.PDFMT_JOB_USER,
                    ownerPassword: env.PDFMT_JOB_OWNER,
                    "256bit": {
                        print: (if flag("print") == "y" then "full" else "none" end),
                        extract: flag("copy"),
                        modifyOther: flag("modify"),
                        annotate: flag("annotate"),
                        form: flag("form"),
                        assemble: flag("assemble"),
                        accessibility: "y"
                    }
                }
            }
        ' > "${job_file}" ); then
        rm -f -- "${job_file}"
        _log_error "Unable to prepare the encryption"
        return 1
    fi

    local exit_code=0
    _qpdf_run "--job-json-file=${job_file}" || exit_code=$?
    rm -f -- "${job_file}"

    if (( exit_code != 0 )) || ! _pdf_password_opens "${protected_file}" "${PDF_NEW_OWNER_PASSWORD}"; then
        rm -f -- "${protected_file}"
        _log_error "Unable to protect the output file '${output_file}'. It has not been written."
        return 1
    fi

    mv -- "${protected_file}" "${output_file}"
}

#######################################################################################################################
# Prints the encryption and the permissions of a PDF file.
#
# Arguments:
#   $1: PDF file
# Outputs:
#   - The description
#   - Outputs a message to STDERR if the file can not be opened
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_security_show()
{
    local -r file="${1}"

    local encrypted=0
    qpdf --is-encrypted "${file}" >/dev/null 2>&1 || encrypted=$?

    local password=""
    local user_password="no"
    if (( encrypted == 0 )); then
        _pdf_work_dir_create || return $?

        _pdf_password_opens "${file}" "" || user_password="yes (needed to open)"
        _pdf_password_find "${file}" || return $?
        password="${PDF_PROTECTION_PASSWORD}"
    else
        _pdf_work_dir_create || return $?
    fi

    local -r password_file="${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}"
    ( umask 022; printf '%s\n' "${password}" > "${password_file}" ) || return 1

    local json
    if ! json="$(_qpdf_run "--password-file=${password_file}" "--json=${QPDF_JSON_VERSION}" --json-key=encrypt "${file}")"; then
        rm -f -- "${password_file}"
        _log_error "Unable to read '${file}'"
        return 1
    fi
    rm -f -- "${password_file}"

    jq -r --arg user_password "${user_password}" '
        def yes_no: if . then "yes" else "no" end;
        def method:
            if .method == "AESv3" then "AES-256"
            elif .method == "AESv2" then "AES-128 (outdated)"
            elif .method == "RC4" then "RC4 \(.bits) bit (outdated)"
            else .method
            end;
        .encrypt
        | "Encryption:      " + (if .encrypted then (.parameters | method) else "none" end),
          "User password:   " + $user_password,
          "",
          "Permissions:",
          "  print          " + (.capabilities | if .printhigh then "yes" elif .printlow then "low resolution only" else "no" end),
          "  copy           " + (.capabilities.extract | yes_no),
          "  modify         " + (.capabilities.modifyother | yes_no),
          "  annotate       " + (.capabilities.modifyannotations | yes_no),
          "  form           " + (.capabilities.modifyforms | yes_no),
          "  assemble       " + (.capabilities.modifyassembly | yes_no)
    ' <<< "${json}"
}
