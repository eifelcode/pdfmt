function command_ocr_show()
{
    if (( $# < 1 )); then
        _usage $# password-file <<TEXT
Display the extracted OCR text layer of a PDF document

Usage:
  pdfmt ocr show <input file>

Examples:
  pdfmt ocr show document.pdf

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
    _pdf_open_inputs read "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # without the text of annotations: a comment on a scan is no recognized text
    _pdf_ocr_page_text "${PDF_FILE}"
}
