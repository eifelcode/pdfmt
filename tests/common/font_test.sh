#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_assert_valid()
{
    local exit_code=0
    local output
    local font

    for font in "${FONT_NAMES[@]}"; do
        exit_code=0
        _font_assert_valid "${font}" || exit_code=$?
        assert_same "0" "${exit_code}" "${font}"
    done

    # TrueType fonts and unknown names are not supported
    for font in "" "helvetica" "Arial" "DejaVuSans-Bold.ttf" "/usr/share/fonts/DejaVuSans.ttf" "Symbol"; do
        exit_code=0
        output="$(_font_assert_valid "${font}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "'${font}'"
        assert_contains "Unsupported font '${font}'" "${output}"
        assert_contains "Helvetica-Bold" "${output}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_get_widths()
{
    local font
    local -a widths

    for font in "${FONT_NAMES[@]}"; do
        read -ra widths <<< "$(_font_get_widths "${font}")"
        assert_same "224" "${#widths[@]}" "${font}: number of widths (codes 32-255)"
    done

    # widths of the Adobe font metrics (AFM): space, A, a, W
    read -ra widths <<< "$(_font_get_widths "Helvetica")"
    assert_same "278 667 556 944" "${widths[0]} ${widths[33]} ${widths[65]} ${widths[55]}"
    read -ra widths <<< "$(_font_get_widths "Helvetica-Bold")"
    assert_same "278 722 556 944" "${widths[0]} ${widths[33]} ${widths[65]} ${widths[55]}"
    read -ra widths <<< "$(_font_get_widths "Times-Roman")"
    assert_same "250 722 444 944" "${widths[0]} ${widths[33]} ${widths[65]} ${widths[55]}"
    read -ra widths <<< "$(_font_get_widths "Times-BoldItalic")"
    assert_same "250 667 500 889" "${widths[0]} ${widths[33]} ${widths[65]} ${widths[55]}"
    read -ra widths <<< "$(_font_get_widths "Courier-Oblique")"
    assert_same "600 600 600 600" "${widths[0]} ${widths[33]} ${widths[65]} ${widths[55]}"

    # oblique variants have the widths of the upright variants
    assert_same "$(_font_get_widths "Helvetica")" "$(_font_get_widths "Helvetica-Oblique")"
    assert_same "$(_font_get_widths "Helvetica-Bold")" "$(_font_get_widths "Helvetica-BoldOblique")"

    local exit_code=0
    _font_get_widths "Arial" >/dev/null 2>&1 || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_get_cap_height()
{
    assert_same "718" "$(_font_get_cap_height "Helvetica-Bold")"
    assert_same "662" "$(_font_get_cap_height "Times-Italic")"
    assert_same "562" "$(_font_get_cap_height "Courier")"

    local exit_code=0
    _font_get_cap_height "Arial" >/dev/null 2>&1 || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_encode_text()
{
    local exit_code=0

    # ASCII stays the same
    assert_same "Paid 2026-11-29" "$(_font_encode_text "Paid 2026-11-29")"

    # umlauts and the euro sign become single bytes of Windows-1252: ä=E4 ß=DF €=80
    assert_same "e4 df 80" "$(_font_encode_text "äß€" | od -An -tx1 | tr -s ' ' | sed 's/^ //;s/ $//')"

    # an empty text is fine
    exit_code=0
    _font_encode_text "" >/dev/null || exit_code=$?
    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_encode_text_unsupported_characters()
{
    local exit_code=0
    local output

    # characters that are not part of Windows-1252
    output="$(_font_encode_text "日本語" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "not available in the fonts" "${output}"

    # control characters
    exit_code=0
    output="$(_font_encode_text $'two\nlines' 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "must not contain line breaks" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_get_text_width()
{
    # "Paid" in Helvetica-Bold: P=667 a=556 i=278 d=611
    assert_same "2112" "$(_font_get_text_width "Helvetica-Bold" "Paid")"

    # Courier: 600 for every character
    assert_same "2400" "$(_font_get_text_width "Courier" "Paid")"

    assert_same "0" "$(_font_get_text_width "Helvetica" "")"

    # bytes of Windows-1252 count once (ä = E4 = 556 in Helvetica)
    assert_same "556" "$(_font_get_text_width "Helvetica" "$(_font_encode_text "ä")")"

    local exit_code=0
    _font_get_text_width "Arial" "x" >/dev/null 2>&1 || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_font_escape_pdf_string()
{
    assert_same "Paid 2026" "$(_font_escape_pdf_string "Paid 2026")"

    # parentheses and backslashes are escaped
    assert_same '\(ok\) a\\b' "$(_font_escape_pdf_string '(ok) a\b')"

    # bytes outside of ASCII become octal escapes: ü = FC = 374, ß = DF = 337
    assert_same 'Gr\374\337e' "$(_font_escape_pdf_string "$(_font_encode_text "Grüße")")"
}
