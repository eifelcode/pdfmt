function command_sort_reverse()
{
    if (( $# < 2 )); then
        _usage $# password-file force <<TEXT
Reverse the page order of a PDF

Usage:
  pdfmt sort reverse <input file> <output file>

Examples:
  pdfmt sort reverse input.pdf output.pdf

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
    _pdf_open_inputs write "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    _pdf_output_begin "${output_file}"
    _pdf_select_pages "${PDF_FILE}" "${PDF_OUTPUT}" "z-1" || return $?
    _pdf_output_finish "${output_file}"
}
