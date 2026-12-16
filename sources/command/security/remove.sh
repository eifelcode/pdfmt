function command_security_remove()
{
    if (( $# < 2 )); then
        _usage $# password-file force <<TEXT
Remove all passwords and restrictions

Usage:
  pdfmt security remove <input file> <output file>

Any password that opens the file is sufficient. Files that open without a password, but restrict e.g. printing, need
no password at all.

Examples:
  pdfmt security remove protected.pdf free.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r output_file="${2:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # "read": the protection of the input file is not given to the output file
    _pdf_open_inputs read "${input_file}" || return $?
    _pdf_work_dir_create || return $?

    local -r plain_file="${PDF_WORK_DIR}/unprotected.pdf"
    _qpdf_run --decrypt "${PDF_FILE}" "${plain_file}" || return $?

    mv -- "${plain_file}" "${output_file}"
}
