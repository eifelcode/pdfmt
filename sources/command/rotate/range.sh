function command_rotate_range()
{
    if (( $# < 4 )); then
        _usage $# password-file force <<TEXT
Rotate a specific range of pages (e.g., 1-5)

Usage:
  pdfmt rotate range <input file> <range> <angle> <output file>

The angle is 90, 180 or 270 (clockwise) or -90, -180, -270 (counterclockwise).

Examples:
  pdfmt rotate range input.pdf 1-4,7 90 output.pdf
  (This would rotate pages 1 to 4 and page 7 by 90 degrees clockwise)

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r rotate_ranges="${2:-}"
    local -r angle="${3:-}"
    local -r output_file="${4:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?
    _pdf_assert_rotation_angle "${angle}" || return $?
    _pdf_open_inputs write "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    local num_pages
    num_pages="$(_pdf_get_num_pages "${PDF_FILE}")" || return $?

    local expanded_pages
    if ! expanded_pages=$(_pdf_parse_ranges "${rotate_ranges}" "${num_pages}"); then
        _log_error "Invalid range provided. Aborting."
        return 1
    fi

    local -a pages=()
    read -ra pages <<< "${expanded_pages}"

    _pdf_output_begin "${output_file}"
    _pdf_rotate_pages "${PDF_FILE}" "${PDF_OUTPUT}" "${angle}" "${pages[@]}" || return $?
    _pdf_output_finish "${output_file}"
}
