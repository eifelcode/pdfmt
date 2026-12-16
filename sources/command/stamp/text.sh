# shellcheck disable=SC2153     # the STAMP_TEXT_* variables are set by _config_load_stamp_text
function command_stamp_text()
{
    if (( $# < 3 )); then
        _usage $# stamp.text.font stamp.text.font.size stamp.text.font.color stamp.text.position stamp.text.margin stamp.text.shadow password-file force <<TEXT
Add a custom text stamp to a PDF

Usage:
  pdfmt stamp text <input file> <text> <output file>

Examples:
  pdfmt stamp text input.pdf "invoice paid on 20.07.2027" output.pdf

The stamp is real PDF text. Font, size, color and position are configured in:
  ~/.config/pdfmt/stamp_text.conf

Only the standard PDF fonts are possible (Helvetica, Times and Courier with their bold and italic variants), no
TrueType fonts. The text can contain the Latin characters of Windows-1252.

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    _config_load_stamp_text

    local -r input_file="${1:-}"
    local -r text="${2:-}"
    local -r output_file="${3:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    local -r please_check="Please check ~/.config/pdfmt/stamp_text.conf"
    local -r number_pattern='^([0-9]+\.?[0-9]*|\.[0-9]+)$'

    if [[ "${STAMP_TEXT_FONT_FILE_CONFIGURED}" == "yes" ]]; then
        _log_warning "stamp.text.font.file is not supported anymore, TrueType fonts can not be used. The font is set by stamp.text.font now. ${please_check}"
    fi

    _font_assert_valid "${STAMP_TEXT_FONT}" || return $?
    _assert_matches_regex "${number_pattern}" "${STAMP_TEXT_FONT_SIZE}" "Configured font size is invalid: '${STAMP_TEXT_FONT_SIZE}'. ${please_check}" || return $?
    _assert_matches_regex '^#[0-9A-Fa-f]{6}$' "${STAMP_TEXT_FONT_COLOR}" "Configured font color is invalid: '${STAMP_TEXT_FONT_COLOR}' (expected #RRGGBB). ${please_check}" || return $?
    _assert_matches_regex '^(topleft|topright|bottomleft|bottomright|center)$' "${STAMP_TEXT_POSITION}" "Configured position is invalid: '${STAMP_TEXT_POSITION}' (expected topleft, topright, bottomleft, bottomright or center). ${please_check}" || return $?
    _assert_matches_regex "${number_pattern}" "${STAMP_TEXT_MARGIN}" "Configured margin is invalid: '${STAMP_TEXT_MARGIN}'. ${please_check}" || return $?
    _assert_matches_regex '^(yes|no)$' "${STAMP_TEXT_SHADOW}" "Configured shadow is invalid: '${STAMP_TEXT_SHADOW}' (expected yes or no). ${please_check}" || return $?

    if [[ "${STAMP_TEXT_FONT_SIZE}" =~ ^0*\.?0*$ ]]; then
        _log_error "Configured font size must be greater than 0. ${please_check}"
        return 1
    fi

    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?
    _pdf_open_inputs write "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # The stamp is a PDF with one page for every page of the input file (same visible area and rotation)
    local geometry
    geometry="$(_pdf_get_page_geometry "${PDF_FILE}")" || return $?

    local -r stamp_file="$(_create_temp_file .pdf)"
    FILES_TO_CLEANUP+=("$stamp_file")

    _pdf_create_stamp \
        "${stamp_file}" \
        "${STAMP_TEXT_FONT}" \
        "${STAMP_TEXT_FONT_SIZE}" \
        "${STAMP_TEXT_FONT_COLOR}" \
        "${STAMP_TEXT_POSITION}" \
        "${STAMP_TEXT_MARGIN}" \
        "${STAMP_TEXT_SHADOW}" \
        "${text}" <<< "${geometry}" || return $?

    _pdf_output_begin "${output_file}"
    _pdf_overlay "${PDF_FILE}" "${stamp_file}" "${PDF_OUTPUT}" || return $?
    _pdf_output_finish "${output_file}"
}
