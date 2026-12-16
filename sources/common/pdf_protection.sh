# Password protected PDF files.
#
# A command opens its input files with _pdf_open_inputs. Protected files are decrypted into a private temporary
# directory, so the command (and qpdf, pdftotext, ocrmypdf, ...) works with plain files and does not have to know about
# passwords. Output files get the protection of the input file again: same passwords, same permissions.
#
#   _pdf_open_inputs write "${input_file}" || return $?      # the files to work with are in PDF_FILES, the first one in PDF_FILE
#   _pdf_output_begin "${output_file}"     || return $?      # the file to write to is in PDF_OUTPUT
#   ... create "${PDF_OUTPUT}" from "${PDF_FILE}" ...
#   _pdf_output_finish "${output_file}"                      # protects the result and puts it in place
#
# The password of a protected file comes from --password-file=<file>, from the environment variable PDFMT_PASSWORD or
# from a prompt in the terminal. It is never passed to another program as an argument (arguments can be seen by other
# users, e.g. with ps): qpdf reads it from a file.

# Private temporary directory (mode 700) of this call
PDF_WORK_DIR=""

# Files in the work directory that are read by qpdf. On some systems (e.g. Ubuntu 26.04) qpdf is confined by AppArmor and
# can only open files that end with .pdf, .qdf or .json, so they need one of these extensions, whatever they contain.
PDF_PASSWORD_FILE_NAME="password.json"
PDF_ARGUMENTS_FILE_NAME="arguments.json"

# Result of _pdf_open_inputs
PDF_FILE=""
PDF_FILES=()

# Result of _pdf_output_begin
PDF_OUTPUT=""

# The input file whose protection is given to the output files (empty: the input files are not protected), and the
# password that opens it
PDF_PROTECTION_SOURCE=""
PDF_PROTECTION_PASSWORD=""

# The password that was given by the user (file, environment or prompt), once it is known
PDF_PASSWORD=""

# The terminal the user is asked on (replaced in tests)
PDF_TTY="/dev/tty"

#######################################################################################################################
# Creates the private temporary directory (PDF_WORK_DIR), if it does not exist yet. Must not be called in a subshell.
#######################################################################################################################
function _pdf_work_dir_create()
{
    [[ -n "${PDF_WORK_DIR}" && -d "${PDF_WORK_DIR}" ]] && return 0

    PDF_WORK_DIR="$(mktemp -d)" || {
        _log_error "Failed to create a temporary directory"
        return 1
    }
    FILES_TO_CLEANUP+=("${PDF_WORK_DIR}")
}

#######################################################################################################################
# Checks whether the given password opens the given protected PDF file.
#
# Arguments:
#   $1: PDF file
#   $2: Password (may be empty)
# Returns:
#   0 if the password opens the file, 1 otherwise
#######################################################################################################################
function _pdf_password_opens()
{
    local -r file="${1}"
    local -r password_file="${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}"

    ( umask 022; printf '%s\n' "${2}" > "${password_file}" ) || return 1

    # exit code 3: the file is encrypted and the supplied password is correct
    local exit_code=0
    qpdf "--password-file=${password_file}" --requires-password "${file}" >/dev/null 2>&1 || exit_code=$?
    rm -f -- "${password_file}"

    (( exit_code == 3 ))
}

#######################################################################################################################
# Checks whether the user can be asked for a password.
#######################################################################################################################
function _pdf_password_can_prompt()
{
    [[ -t 2 ]] && { : < "${PDF_TTY}"; } 2>/dev/null
}

#######################################################################################################################
# Asks the user for the password of the given file and prints it. The input is not shown.
#
# Arguments:
#   $1: PDF file
#######################################################################################################################
function _pdf_password_prompt()
{
    _pdf_password_prompt_text "Password for ${1}: "
}

#######################################################################################################################
# Asks the user for a password with the given text and prints the password. The input is not shown.
#
# Arguments:
#   $1: The text of the prompt
#######################################################################################################################
function _pdf_password_prompt_text()
{
    local password=""
    IFS= read -r -s -p "${1}" password < "${PDF_TTY}" || return 1
    printf '\n' >&2

    printf '%s\n' "${password}"
}

#######################################################################################################################
# Finds the password that opens the given protected PDF file and stores it in PDF_PROTECTION_PASSWORD. The work
# directory has to exist.
#
# Files that only restrict permissions open with an empty password. Otherwise the password is taken from
# --password-file, from PDFMT_PASSWORD or the user is asked for it (three attempts).
#
# Arguments:
#   $1: PDF file
# Outputs:
#   Outputs a message to STDERR if there is no password that opens the file
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_password_find()
{
    local -r file="${1}"

    PDF_PROTECTION_PASSWORD=""
    _pdf_password_opens "${file}" "" && return 0

    local password=""

    # a password that opened another file of this call
    if [[ -n "${PDF_PASSWORD}" ]] && _pdf_password_opens "${file}" "${PDF_PASSWORD}"; then
        PDF_PROTECTION_PASSWORD="${PDF_PASSWORD}"
        return 0
    fi

    local password_file
    password_file="$(_option_get password-file)"
    if [[ -n "${password_file}" ]]; then
        if [[ ! -r "${password_file}" || -d "${password_file}" ]]; then
            _log_error "The password file can not be read: ${password_file}"
            return 1
        fi

        # (the last line of a file does not need a line break)
        IFS= read -r password < "${password_file}" || [[ -n "${password}" ]] || {
            _log_error "The password file is empty: ${password_file}"
            return 1
        }
        password="${password%$'\r'}"

        if ! _pdf_password_opens "${file}" "${password}"; then
            _log_error "The password of the file '${password_file}' does not open '${file}'"
            return 1
        fi

    elif [[ -n "${PDFMT_PASSWORD:-}" ]]; then
        password="${PDFMT_PASSWORD}"

        if ! _pdf_password_opens "${file}" "${password}"; then
            _log_error "The password of PDFMT_PASSWORD does not open '${file}'"
            return 1
        fi

    elif _pdf_password_can_prompt; then
        local attempt
        for (( attempt=1; ; attempt++ )); do
            password="$(_pdf_password_prompt "${file}")" || return 1
            _pdf_password_opens "${file}" "${password}" && break

            if (( attempt == 3 )); then
                _log_error "Wrong password for '${file}'"
                return 1
            fi
            _log_error "Wrong password, please try again"
        done

    else
        _log_error "'${file}' is protected with a password. Set the environment variable PDFMT_PASSWORD or use --password-file=<file>"
        return 1
    fi

    PDF_PASSWORD="${password}"
    PDF_PROTECTION_PASSWORD="${password}"
}

#######################################################################################################################
# Prints what a protected PDF file looks like to qpdf: revision, permissions and encryption methods.
#
# Arguments:
#   $1: PDF file
#   $2: Password that opens the file
#######################################################################################################################
function _pdf_protection_describe()
{
    local -r password_file="${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}"
    ( umask 022; printf '%s\n' "${2}" > "${password_file}" ) || return 1

    local description
    description="$(_qpdf_run "--password-file=${password_file}" --show-encryption "${1}" 2>/dev/null)" || {
        rm -f -- "${password_file}"
        return 1
    }
    rm -f -- "${password_file}"

    # with a wrong password qpdf does not fail, it says "Incorrect password supplied" and prints the details anyway
    grep -q '^Supplied password is ' <<< "${description}" || return 1

    grep -v -E '^(User password|Supplied password)' <<< "${description}"
}

#######################################################################################################################
# Opens the input files of a command. Has to be called once per command with all input files, not in a subshell.
#
# The paths of files to work with are stored in PDF_FILES (same order, the first one also in PDF_FILE): the file itself
# if it is not protected, a decrypted copy otherwise.
#
# In the mode "write" the protection is remembered for the output files (see _pdf_output_begin). It is an error if
# - a file uses outdated encryption (only AES-256 is written), or
# - several files are protected differently, because it would be unclear how to protect the output.
#
# Usage:
#   _pdf_open_inputs read "${input_file}" || return $?
#   _pdf_open_inputs write "${front_file}" "${back_file}" || return $?
#
# Arguments:
#   $1: "read" if the command only reads the files, "write" if it creates PDF files from them
#   $@: The input files
# Outputs:
#   Outputs a message to STDERR if a file can not be opened
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_open_inputs()
{
    local -r mode="${1}"
    shift

    PDF_FILE=""
    PDF_FILES=()
    PDF_OUTPUT=""
    PDF_PROTECTION_SOURCE=""
    PDF_PROTECTION_PASSWORD=""

    local protection_source="" protection_password="" protection=""
    local file description plain_file encrypted
    local number=0

    for file in "$@"; do
        number=$(( number + 1 ))

        # exit code 0: encrypted. Everything else (not encrypted, no PDF at all) is handled by the command as before
        encrypted=0
        qpdf --is-encrypted "${file}" >/dev/null 2>&1 || encrypted=$?
        if (( encrypted != 0 )); then
            PDF_FILES+=("${file}")
            continue
        fi

        _pdf_work_dir_create || return $?
        _pdf_password_find "${file}" || return $?

        if [[ "${mode}" == "write" ]]; then
            description="$(_pdf_protection_describe "${file}" "${PDF_PROTECTION_PASSWORD}")" || {
                _log_error "Unable to determine the encryption of '${file}'"
                return 1
            }

            # revision 5 and 6 are AES-256
            if ! grep -q -E '^R = [56]$' <<< "${description}"; then
                _log_error "'${file}' uses outdated encryption. pdfmt only writes PDF files with AES-256 and will not create a new file with the old encryption. Remove it with 'pdfmt security remove' or replace it with 'pdfmt security set'."
                return 1
            fi

            if [[ -z "${protection_source}" ]]; then
                protection_source="${file}"
                protection_password="${PDF_PROTECTION_PASSWORD}"
                protection="${description}"
            elif [[ "${description}" != "${protection}" || "${PDF_PROTECTION_PASSWORD}" != "${protection_password}" ]]; then
                _log_error "'${protection_source}' and '${file}' are protected differently (password or permissions), so it is unclear how to protect the output file"
                return 1
            fi
        fi

        plain_file="${PDF_WORK_DIR}/input-${number}.pdf"
        ( umask 022; printf '%s\n' "${PDF_PROTECTION_PASSWORD}" > "${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}" ) || return 1
        local exit_code=0
        ( umask 022; _qpdf_run "--password-file=${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}" --decrypt "${file}" "${plain_file}" ) || exit_code=$?
        rm -f -- "${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}"

        if (( exit_code != 0 )); then
            _log_error "Unable to open the protected file '${file}'"
            return 1
        fi

        PDF_FILES+=("${plain_file}")
    done

    PDF_FILE="${PDF_FILES[0]}"
    PDF_PROTECTION_SOURCE="${protection_source}"
    PDF_PROTECTION_PASSWORD="${protection_password}"
}

#######################################################################################################################
# Puts a created PDF file in place: it is moved to the output file, with the protection of the input file if there is
# one. An unprotected version of a protected document is never written to the output path.
#
# Arguments:
#   $1: The created (plain) PDF file
#   $2: The output file
# Outputs:
#   Outputs a message to STDERR on failure
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_output_store()
{
    local -r plain_file="${1}"
    local -r output_file="${2}"

    if [[ -z "${PDF_PROTECTION_SOURCE}" ]]; then
        mv -- "${plain_file}" "${output_file}"
        return $?
    fi

    local -r arguments_file="${PDF_WORK_DIR}/${PDF_ARGUMENTS_FILE_NAME}"
    local -r protected_file="${PDF_WORK_DIR}/protected.pdf"

    ( umask 022; printf '%s\n' "--copy-encryption=${PDF_PROTECTION_SOURCE}" "--encryption-file-password=${PDF_PROTECTION_PASSWORD}" > "${arguments_file}" ) || return 1

    local exit_code=0
    _qpdf_run "${plain_file}" "@${arguments_file}" "${protected_file}" || exit_code=$?
    rm -f -- "${arguments_file}"

    if (( exit_code != 0 )); then
        rm -f -- "${protected_file}"
        _log_error "Unable to protect the output file '${output_file}'. It has not been written."
        return 1
    fi

    mv -- "${protected_file}" "${output_file}" || return 1
    rm -f -- "${plain_file}"
}

#######################################################################################################################
# Sets PDF_OUTPUT to the path a command has to write its result to: the output file itself, or a temporary file if the
# result has to be protected (see _pdf_output_finish).
#
# Arguments:
#   $1: The output file
#######################################################################################################################
function _pdf_output_begin()
{
    if [[ -z "${PDF_PROTECTION_SOURCE}" ]]; then
        PDF_OUTPUT="${1}"
    else
        PDF_OUTPUT="${PDF_WORK_DIR}/output.pdf"
    fi
}

#######################################################################################################################
# Finishes the output file that was started with _pdf_output_begin.
#
# Arguments:
#   $1: The output file
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_output_finish()
{
    [[ "${PDF_OUTPUT}" == "${1}" ]] && return 0

    _pdf_output_store "${PDF_OUTPUT}" "${1}"
}

#######################################################################################################################
# Splits the opened input file (PDF_FILE) into the files "<output prefix><number>.pdf", with the protection of the input
# file. See _pdf_split_pages.
#
# Arguments:
#   $1: Prefix of the output files
#   $2: Number of pages per file
#   $3: Number of files that will be created
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_output_split()
{
    local -r output_prefix="${1}"
    local -r pages_per_file="${2}"
    local -r num_files="${3}"

    if [[ -z "${PDF_PROTECTION_SOURCE}" ]]; then
        _pdf_split_pages "${PDF_FILE}" "${output_prefix}" "${pages_per_file}"
        return $?
    fi

    local -r plain_prefix="${PDF_WORK_DIR}/part_"
    _pdf_split_pages "${PDF_FILE}" "${plain_prefix}" "${pages_per_file}" || return $?

    local number
    for (( number=1; number<=num_files; number++ )); do
        _pdf_output_store "${plain_prefix}${number}.pdf" "${output_prefix}${number}.pdf" || return $?
    done
}

#######################################################################################################################
# Prepares the password for a workflow script, which usually calls pdfmt several times:
#
# - --password-file is made absolute, because the script may change the directory
# - a password file that can only be read once (e.g. --password-file=<(pass show invoices)) is read now and passed on
#   as PDFMT_PASSWORD
# - without a password, the user is asked once if one of the arguments is a protected file, instead of being asked by
#   every pdfmt call of the script. The password is passed on as PDFMT_PASSWORD.
#
# Has to be called before the options are exported.
#
# Arguments:
#   $@: The arguments of the workflow
# Outputs:
#   Outputs a message to STDERR if the password can not be determined
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_password_prepare_workflow()
{
    # the files with the new passwords of "security set": like --password-file below
    local kind option file variable new_password
    for kind in owner user; do
        option="${kind}-password-file"
        file="$(_option_get "${option}")"
        [[ -n "${file}" ]] || continue

        if [[ -f "${file}" ]]; then
            [[ "${file}" == /* ]] || PDFMT_OPTIONS["${option}"]="${PWD}/${file}"
            continue
        fi

        new_password="$(_pdf_security_read_new_password "${kind}")" || return 1
        variable="PDFMT_${kind^^}_PASSWORD"
        export "${variable}=${new_password}"
        unset "PDFMT_OPTIONS[${option}]" "$(_option_get_env_name "${option}")"
    done

    local password_file
    password_file="$(_option_get password-file)"

    if [[ -n "${password_file}" ]]; then
        if [[ -f "${password_file}" ]]; then
            # shellcheck disable=SC2034     # PDFMT_OPTIONS is used by options.sh
            [[ "${password_file}" == /* ]] || PDFMT_OPTIONS["password-file"]="${PWD}/${password_file}"
            return 0
        fi

        local password=""
        if [[ -d "${password_file}" || ! -r "${password_file}" ]]; then
            _log_error "The password file can not be read: ${password_file}"
            return 1
        fi
        IFS= read -r password < "${password_file}" || [[ -n "${password}" ]] || {
            _log_error "The password file is empty: ${password_file}"
            return 1
        }

        export PDFMT_PASSWORD="${password%$'\r'}"
        unset 'PDFMT_OPTIONS[password-file]' PDFMT_PASSWORD_FILE
        return 0
    fi

    [[ -z "${PDFMT_PASSWORD:-}" ]] || return 0
    _pdf_password_can_prompt || return 0
    command -v qpdf >/dev/null 2>&1 || return 0

    local argument
    for argument in "$@"; do
        [[ -f "${argument}" ]] || continue
        qpdf --is-encrypted "${argument}" >/dev/null 2>&1 || continue

        _pdf_work_dir_create || return $?
        _pdf_password_find "${argument}" || return $?

        if [[ -n "${PDF_PROTECTION_PASSWORD}" ]]; then
            export PDFMT_PASSWORD="${PDF_PROTECTION_PASSWORD}"
            break
        fi
    done
}
