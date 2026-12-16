function command_security_show()
{
    if (( $# < 1 )); then
        _usage $# password-file <<TEXT
Show the encryption and the permissions

Usage:
  pdfmt security show <input file>

Examples:
  pdfmt security show document.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_installed jq || return $?
    _assert_is_file "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    _pdf_security_show "${input_file}"
}
