function command_ocr_exists()
{
    if (( $# < 1 )); then
        _usage $# password-file <<TEXT
Check if a PDF document contains an OCR/text layer

Usage:
  pdfmt ocr exists <input file>

Examples:
  pdfmt ocr exists document.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_installed pdftotext || return $?
    _assert_is_installed jq || return $?
    _assert_is_file "${input_file}" || return $?

    # exit code 1 means "no text", so a file that can not be opened has its own exit code
    _pdf_open_inputs read "${input_file}" || return 2


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # Extract text stream and test if at least one alphanumeric character exists.
    _pdf_work_dir_create || return 2
    local text
    text="$(_pdf_ocr_page_text "${PDF_FILE}" || true)"

    if grep -q '[[:alnum:]]' <<< "${text}"; then
        echo "true"
        return 0
    else
        echo "false"
        return 1
    fi
}
