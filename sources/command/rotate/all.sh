function command_rotate_all()
{
    if (( $# < 3 )); then
        _usage $# password-file force <<TEXT
Rotate all pages

Usage:
  pdfmt rotate all <input file> <angle> <output file>

The angle is 90, 180 or 270 (clockwise) or -90, -180, -270 (counterclockwise).

Examples:
  pdfmt rotate all input.pdf 90 output.pdf
  pdfmt rotate all input.pdf -90 output.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r angle="${2:-}"
    local -r output_file="${3:-}"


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

    local -a pages=()
    mapfile -t pages < <(seq 1 "${num_pages}")

    _pdf_output_begin "${output_file}"
    _pdf_rotate_pages "${PDF_FILE}" "${PDF_OUTPUT}" "${angle}" "${pages[@]}" || return $?
    _pdf_output_finish "${output_file}"
}
