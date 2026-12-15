# The standard fonts every PDF viewer provides without embedding (PDF "base 14" fonts without the symbol fonts).
# Other fonts, e.g. TrueType fonts, are not supported: they would have to be embedded into the PDF.
# (declare -gr: in Bash 4.3 "readonly" creates a local variable if the file is sourced from a function, as the tests do)
declare -gra FONT_NAMES=(
    Helvetica Helvetica-Bold Helvetica-Oblique Helvetica-BoldOblique
    Times-Roman Times-Bold Times-Italic Times-BoldItalic
    Courier Courier-Bold Courier-Oblique Courier-BoldOblique
)

#######################################################################################################################
# Asserts that the given name is the name of a supported font (see FONT_NAMES).
#
# Usage:
#   _font_assert_valid "Helvetica-Bold"
#
# Arguments:
#   $1: Font name
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _font_assert_valid()
{
    local -r font="${1:-}"

    local name
    for name in "${FONT_NAMES[@]}"; do
        if [[ "${name}" == "${font}" ]]; then
            return 0
        fi
    done

    _log_error "Unsupported font '${font}'. Supported fonts: ${FONT_NAMES[*]}"
    return 1
}

#######################################################################################################################
# Prints the character widths (in 1/1000 em, codes 32-255 of the WinAnsi encoding) of the given font.
#
# Usage:
#   _font_get_widths "Helvetica-Bold"
#
# Arguments:
#   $1: Font name
# Outputs:
#   The widths, separated by spaces
# Returns:
#   0 on success, 1 for an unsupported font
#######################################################################################################################
function _font_get_widths()
{
    _font_assert_valid "${1:-}" || return 1

    case "${1}" in
        Helvetica|Helvetica-Oblique)          echo "${FONT_WIDTHS_HELVETICA}" ;;
        Helvetica-Bold|Helvetica-BoldOblique) echo "${FONT_WIDTHS_HELVETICA_BOLD}" ;;
        Times-Roman)                          echo "${FONT_WIDTHS_TIMES_ROMAN}" ;;
        Times-Bold)                           echo "${FONT_WIDTHS_TIMES_BOLD}" ;;
        Times-Italic)                         echo "${FONT_WIDTHS_TIMES_ITALIC}" ;;
        Times-BoldItalic)                     echo "${FONT_WIDTHS_TIMES_BOLD_ITALIC}" ;;
        Courier*)                             echo "${FONT_WIDTHS_COURIER}" ;;
    esac
}

#######################################################################################################################
# Prints the height of the capital letters (in 1/1000 em) of the given font.
#
# Usage:
#   _font_get_cap_height "Times-Roman"
#
# Arguments:
#   $1: Font name
# Outputs:
#   The cap height
# Returns:
#   0 on success, 1 for an unsupported font
#######################################################################################################################
function _font_get_cap_height()
{
    _font_assert_valid "${1:-}" || return 1

    case "${1}" in
        Helvetica*) echo 718 ;;
        Times*)     echo 662 ;;
        Courier*)   echo 562 ;;
    esac
}

#######################################################################################################################
# Converts a text from UTF-8 to the encoding of the fonts (Windows-1252, "WinAnsi").
#
# Usage:
#   encoded="$(_font_encode_text "Grüße")"
#
# Arguments:
#   $1: Text (UTF-8)
# Outputs:
#   - Outputs a message to STDERR if the text can not be encoded or contains control characters
#   - The encoded text (single bytes)
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _font_encode_text()
{
    local -r text="${1:-}"

    if [[ "${text}" =~ [[:cntrl:]] ]]; then
        _log_error "The text must not contain line breaks or other control characters"
        return 1
    fi

    local encoded
    # (the trailing "x" keeps trailing newlines, which can not occur here, and empty texts working)
    if ! encoded="$(printf '%s' "${text}" | iconv -f UTF-8 -t CP1252 2>/dev/null && echo x)"; then
        _log_error "The text contains characters that are not available in the fonts (only Latin characters of Windows-1252 are supported)"
        return 1
    fi

    printf '%s' "${encoded%x}"
}

#######################################################################################################################
# Prints the width of an encoded text (Windows-1252) in the given font, in 1/1000 em.
#
# Usage:
#   units="$(_font_get_text_width "Helvetica-Bold" "$encoded_text")"
#   # width in points = units * font size / 1000
#
# Arguments:
#   $1: Font name
#   $2: Encoded text (single bytes)
# Outputs:
#   The width
# Returns:
#   0 on success, 1 for an unsupported font
#######################################################################################################################
function _font_get_text_width()
{
    local -r font="${1:-}"
    local -r text="${2:-}"

    local widths_line
    widths_line="$(_font_get_widths "${font}")" || return 1

    local -a widths
    read -ra widths <<< "${widths_line}"

    # the text consists of single bytes, which must not be interpreted as multi byte characters
    local LC_ALL=C
    local total=0
    local code
    local i
    for (( i=0; i<${#text}; i++ )); do
        printf -v code '%d' "'${text:i:1}"
        if (( code >= 32 && code <= 255 )); then
            total=$(( total + widths[code - 32] ))
        fi
    done

    echo "${total}"
}

#######################################################################################################################
# Escapes an encoded text (Windows-1252) so that it can be used as string "(...)" in a PDF content stream. The result
# contains only printable ASCII characters.
#
# Usage:
#   escaped="$(_font_escape_pdf_string "$encoded_text")"
#
# Arguments:
#   $1: Encoded text (single bytes)
# Outputs:
#   The escaped text
#######################################################################################################################
function _font_escape_pdf_string()
{
    local -r text="${1:-}"

    local LC_ALL=C
    local result=""
    local char
    local code
    local i
    for (( i=0; i<${#text}; i++ )); do
        char="${text:i:1}"
        printf -v code '%d' "'${char}"

        if (( code < 32 || code > 126 )); then
            printf -v char '\\%03o' "${code}"
        elif [[ "${char}" == "(" || "${char}" == ")" || "${char}" == "\\" ]]; then
            char="\\${char}"
        fi

        result+="${char}"
    done

    printf '%s' "${result}"
}
