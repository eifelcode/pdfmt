function command_merge_duplex()
{
    if (( $# < 3 )); then
        _usage $# password-file force <<TEXT
Interleave two PDFs (front/back scans) into one duplex document

Usage:
  pdfmt merge duplex <input frontside file> <input backside file> <output file>

Examples:
  pdfmt merge duplex frontside.pdf backside.pdf output.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_frontside_file="${1:-}"
    local -r input_backside_file="${2:-}"
    local -r output_file="${3:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_file "${input_frontside_file}" || return $?
    _assert_is_file "${input_backside_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?
    _pdf_open_inputs write "${input_frontside_file}" "${input_backside_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    local -r num_frontside_pages="$(_pdf_get_num_pages "${PDF_FILES[0]}")"
    local -r num_backside_pages="$(_pdf_get_num_pages "${PDF_FILES[1]}")"
    if (( num_frontside_pages != num_backside_pages )); then
        _log_error "Number of pages differs from frontside and backside input files"
        return 1
    fi

    # The backsides are scanned in reverse order: front 1, back last, front 2, back last-1, ...
    _pdf_output_begin "${output_file}"
    _pdf_assemble --collate "${PDF_OUTPUT}" \
        "${PDF_FILES[0]}" "1-z" \
        "${PDF_FILES[1]}" "z-1" || return $?
    _pdf_output_finish "${output_file}"
}
