function command_extract_even()
{
    if (( $# < 2 )); then
        _usage $# password-file force <<TEXT
Extract all even-numbered pages

Usage:
  pdfmt extract even <input file> <output file>

Examples:
  pdfmt extract even input.pdf output.pdf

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

    local -r num_pages="$(_pdf_get_num_pages "${PDF_FILE}")"
    if (( num_pages < 2 )); then
        _log_error "PDF has only 1 page. No even pages to export."
        return 1
    fi


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    local -r keep_pages=$(seq 2 2 "${num_pages}" | tr '\n' ' ')

    read -ra pages_array <<< "$keep_pages"
    _pdf_output_begin "${output_file}"
    _pdf_select_pages "${PDF_FILE}" "${PDF_OUTPUT}" "${pages_array[@]}" || return $?
    _pdf_output_finish "${output_file}"
}
