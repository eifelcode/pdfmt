# Files that were checked by _assert_is_file (the input files of the command)
ASSERTED_FILES=()

#######################################################################################################################
# Asserts that the given program is installed.
#
# Usage:
#   _assert_is_installed "tar"
#   _assert_is_installed "tar" "tar is not installed"
#
# Arguments:
#   $1: Name of the program
#   $2: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_is_installed()
{
    local -r program="${1:-}"
    local -r message="${2:-Could not find program "$program" in "\$PATH", or it is not executable}"
    if ! command -v "$program" >/dev/null 2>&1; then
        _log_error "${message}"
        return 1
    fi
}

#######################################################################################################################
# Asserts whether a given file (not a directory) exists.
#
# Usage:
#   _assert_is_file "/path/to/file"
#   _assert_is_file "/path/to/file" "Interchange file does not exist"
#
# Globals:
#   None
# Arguments:
#   $1: Path to file
#   $2: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_is_file()
{
    local -r path="${1:-}"
    local -r message="${2:-File does not exist: "$path"}"

    if [[ ! -f "$path" ]]; then
        _log_error "${message}"
        return 1
    fi

    # remember the file: with --force an output file is overwritten, but never a file that is read (see
    # _assert_is_not_file)
    ASSERTED_FILES+=("${path}")
}

#######################################################################################################################
# Asserts whether a given file does not exists. With the option --force an existing file is accepted (it will be
# overwritten), unless it is a file that was checked with _assert_is_file before (an input file).
#
# Usage:
#   _assert_is_not_file "/path/to/file"
#   _assert_is_not_file "/path/to/file" "Output file already exist"
#
# Globals:
#   None
# Arguments:
#   $1: Path to file
#   $2: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_is_not_file()
{
    local -r path="${1:-}"
    local -r message="${2:-File already exists: ${path}}"

    if [[ -f "$path" ]]; then
        if ! _option_is_set force; then
            _log_error "${message}"
            return 1
        fi

        # --force: the existing file is overwritten, but not if it is a file that is read by the command
        local file
        for file in ${ASSERTED_FILES[@]+"${ASSERTED_FILES[@]}"}; do
            if [[ "${path}" -ef "${file}" ]]; then
                _log_error "The output file is also an input file, it can not be overwritten: ${path}"
                return 1
            fi
        done
    fi
}

#######################################################################################################################
# Asserts whether a given string is not empty.
#
# Usage:
#   _assert_is_not_empty "$value_to_check"
#   _assert_is_not_empty "$value_to_check" "No value set"
#
# Globals:
#   None
# Arguments:
#   $1: Value to check
#   $2: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_is_not_empty()
{
    local -r value="${1:-}"
    local -r message="${2:-Value not set}"

    if [[ -z "$value" ]]; then
        _log_error "${message}"
        return 1
    fi
}

#######################################################################################################################
# Asserts that all characters in the given value are numeric.
#
# Usage:
#   _assert_is_digit "$value_to_check"
#   _assert_is_digit "$value_to_check" "Offset contains non-digit characters"
#
# Globals:
#   None
# Arguments:
#   $1: Value to check
#   $2: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_is_digit()
{
    local -r value="${1:-}"
    local -r message="${2:-The value does not consist entirely of digits: "${value}"}"

    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        _log_error "${message}"
        return 1
    fi
}

#######################################################################################################################
# Asserts that the given value matches the given regex.
#
# Usage:
#   _assert_matches_regex "$pattern" "$value_to_check"
#   _assert_matches_regex "$pattern" "$value_to_check" "Path contains invalid characters"
#
# Globals:
#   None
# Arguments:
#   $1: The regex
#   $2: Value to check
#   $3: (optional) Custom assertion failure message
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _assert_matches_regex()
{
    local -r regex="${1:-}"
    local -r value="${2:-}"
    local -r message="${3:-Value does not match required pattern: ${value}}"

    if [[ ! "${value}" =~ ${regex} ]]; then
        _log_error "${message}"
        return 1
    fi
}
