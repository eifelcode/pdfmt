function command_ocr_remove()
{
    if (( $# < 2 )); then
        _usage $# password-file force <<TEXT
Remove the OCR text layer of a PDF document

Removes the invisible text that OCRmyPDF (also used by "pdfmt ocr add") or Tesseract has put over scanned pages. The
pages look the same afterwards. Other text and pages that contain other text are not touched.

Usage:
  pdfmt ocr remove <input file> <output file>

Examples:
  pdfmt ocr remove input.pdf output.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r output_file="${2:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_installed qpdf || return $?
    _assert_is_installed jq || return $?
    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    _pdf_open_inputs write "${input_file}" || return $?

    _pdf_output_begin "${output_file}"
    _pdf_ocr_remove "${PDF_FILE}" "${PDF_OUTPUT}" || return $?

    # The output file is created in any case (as a copy), so callers can rely on it existing.
    if (( PDF_OCR_REMOVED == 0 )); then
        echo "No OCR text layer of OCRmyPDF or Tesseract found, the file is copied unchanged." >&2
        cp -- "${input_file}" "${output_file}"
        return $?
    fi

    _pdf_output_finish "${output_file}"
}
