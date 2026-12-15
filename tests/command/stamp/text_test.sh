#!/usr/bin/env bash
# shellcheck disable=SC2034     # PDFMT_OPTIONS is used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_HOME="/tmp/bashunit_config_test_$$"
    export HOME="${TEST_HOME}"

    mkdir -p "${HOME}/.config/pdfmt"

    write_config

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/stamp/text.sh"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_HOME}"
}

# Writes the config file; every argument is a line (default: a valid config)
function write_config()
{
    local -a lines=("$@")
    if (( ${#lines[@]} == 0 )); then
        lines=(
            "stamp.text.font=Helvetica-Bold"
            "stamp.text.font.size=22"
            'stamp.text.font.color="#DC143C"'
            "stamp.text.position=topright"
            "stamp.text.margin=40"
            "stamp.text.shadow=yes"
        )
    fi

    printf '%s\n' "${lines[@]}" > "${HOME}/.config/pdfmt/stamp_text.conf"
}

# Prints the text of one page of a PDF in one line
function page_text()
{
    pdftotext -enc UTF-8 -f "${2}" -l "${2}" "${1}" - | tr -s '[:space:]' ' ' | sed 's/ $//'
}

# Prints the words of one page of a PDF, sorted, in one line (the order of the extracted words depends on the
# position of the text on the page and on the version of pdftotext)
function page_words()
{
    pdftotext -enc UTF-8 -f "${2}" -l "${2}" "${1}" - | tr -s '[:space:]' '\n' | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text()
{
    local exit_code=0
    local -r input_file="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output_file="${TEST_HOME}/stamped.pdf"

    command_stamp_text \
        "${input_file}" \
        "TEST STAMP" \
        "${output_file}" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_file_exists "${output_file}"

    local -r input_pages="$(_pdf_get_num_pages "${input_file}")"
    local -r output_pages="$(_pdf_get_num_pages "${output_file}")"

    assert_same "${input_pages}" "${output_pages}"

    # the stamp is real text on every page, the text of the page is still there
    local page
    for (( page=1; page<=output_pages; page++ )); do
        assert_same "TEST STAMP ${page}" "$(page_text "${output_file}" "${page}")"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_changes_rendered_page()
{
    local exit_code=0
    local -r input_file="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output_file="${TEST_HOME}/stamped.pdf"
    local -r before_file="${TEST_HOME}/before"
    local -r after_file="${TEST_HOME}/after"

    command_stamp_text \
        "${input_file}" \
        "TEST STAMP" \
        "${output_file}" || exit_code=$?

    assert_same "0" "${exit_code}"

    pdftoppm \
        -f 1 \
        -singlefile \
        -png \
        "${input_file}" \
        "${before_file}"

    pdftoppm \
        -f 1 \
        -singlefile \
        -png \
        "${output_file}" \
        "${after_file}"

    local difference
    difference="$(compare \
        -metric AE \
        "${before_file}.png" \
        "${after_file}.png" \
        null: 2>&1 || true)"

    assert_not_same "0" "${difference}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_special_characters()
{
    local exit_code=0
    local -r output_file="${TEST_HOME}/stamped.pdf"

    command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" 'Bezahlt (ok) \ Grüße 5€' "${output_file}" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same 'Bezahlt (ok) \ Grüße 5€ 1' "$(page_text "${output_file}" 1)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_rotated_pages()
{
    local exit_code=0
    local -r output_file="${TEST_HOME}/stamped.pdf"

    qpdf "${ROOT_DIR}/tests/_data/pages.pdf" --rotate=+90:2 --rotate=+180:3 --rotate=+270:4 -- "${TEST_HOME}/rotated.pdf"

    command_stamp_text "${TEST_HOME}/rotated.pdf" "Paid" "${output_file}" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "8" "$(_pdf_get_num_pages "${output_file}")"
    assert_same "1 Paid" "$(page_words "${output_file}" 1)"
    assert_same "2 Paid" "$(page_words "${output_file}" 2)"
    assert_same "3 Paid" "$(page_words "${output_file}" 3)"
    assert_same "4 Paid" "$(page_words "${output_file}" 4)"

    # the rotation of the pages is unchanged
    assert_same "$(_pdf_get_page_geometry "${TEST_HOME}/rotated.pdf")" "$(_pdf_get_page_geometry "${output_file}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_all_fonts_and_positions()
{
    local exit_code
    local font
    local position
    local -r output_file="${TEST_HOME}/stamped.pdf"

    for font in "${FONT_NAMES[@]}"; do
        write_config "stamp.text.font=${font}" "stamp.text.position=center"
        rm -f "${output_file}"

        exit_code=0
        command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" || exit_code=$?

        assert_same "0" "${exit_code}" "${font}"
        assert_contains "Paid" "$(page_text "${output_file}" 1)"
    done

    for position in topleft topright bottomleft bottomright center; do
        write_config "stamp.text.position=${position}" "stamp.text.shadow=no"
        rm -f "${output_file}"

        exit_code=0
        command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" || exit_code=$?

        assert_same "0" "${exit_code}" "${position}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_options_of_the_call()
{
    local exit_code=0
    local -r output_file="${TEST_HOME}/stamped.pdf"

    # the config file says Helvetica-Bold at the top right; the options of this call win
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["stamp.text.font"]="Courier"; PDFMT_OPTIONS["stamp.text.position"]="bottomleft"
    command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" || exit_code=$?
    PDFMT_OPTIONS=()

    assert_same "0" "${exit_code}"
    assert_same "/BaseFont /Courier" "$(qpdf --qdf --object-streams=disable "${output_file}" - 2>/dev/null | grep -a "BaseFont" | head -n 1 | sed 's/^ *//')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_default_config_is_valid()
{
    local exit_code=0
    local -r output_file="${TEST_HOME}/stamped.pdf"

    # without a config file, the default config is created and used
    rm -f "${HOME}/.config/pdfmt/stamp_text.conf"

    command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_file_exists "${HOME}/.config/pdfmt/stamp_text.conf"
    assert_same "1 Paid" "$(page_words "${output_file}" 1)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_input_file_not_existing()
{
    local exit_code=0
    local -r input_file="${TEST_HOME}/unknown-file.pdf"
    local -r output_file="${TEST_HOME}/stamped.pdf"

    command_stamp_text \
        "${input_file}" \
        "TEST STAMP" \
        "${output_file}" || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_output_file_exists()
{
    local exit_code=0
    local -r output_file="${TEST_HOME}/stamped.pdf"
    touch "${output_file}"

    command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "0" "$(wc -c < "${output_file}" | tr -d ' ')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_invalid_config()
{
    local exit_code
    local output
    local -r output_file="${TEST_HOME}/stamped.pdf"
    local -r please_check="Please check ~/.config/pdfmt/stamp_text.conf"

    # font: only standard fonts, no TrueType fonts or files
    local font
    for font in "Arial" "${ROOT_DIR}/tests/_data/DejaVuSans-Bold.ttf" ""; do
        write_config "stamp.text.font=${font}"
        exit_code=0
        output="$(command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "font '${font}'"
        assert_contains "Unsupported font" "${output}"
    done

    local setting
    local value
    local message
    while IFS='|' read -r setting value message; do
        write_config "${setting}=${value}"
        exit_code=0
        output="$(command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${setting}=${value}"
        assert_contains "${message}" "${output}"
        assert_contains "${please_check}" "${output}"
        assert_file_not_exists "${output_file}"
    done <<'EOF2'
stamp.text.font.size|big|Configured font size is invalid: 'big'
stamp.text.font.size|-5|Configured font size is invalid: '-5'
stamp.text.font.size|0|Configured font size must be greater than 0
stamp.text.font.size|0.0|Configured font size must be greater than 0
stamp.text.font.color|red|Configured font color is invalid: 'red'
stamp.text.font.color|#FFF|Configured font color is invalid: '#FFF'
stamp.text.font.color|#GG0000|Configured font color is invalid: '#GG0000'
stamp.text.position|middle|Configured position is invalid: 'middle'
stamp.text.margin|wide|Configured margin is invalid: 'wide'
stamp.text.margin|-1|Configured margin is invalid: '-1'
stamp.text.shadow|maybe|Configured shadow is invalid: 'maybe'
EOF2
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_unsupported_characters()
{
    local exit_code=0
    local output
    local -r output_file="${TEST_HOME}/stamped.pdf"

    output="$(command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "日本語" "${output_file}" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "not available in the fonts" "${output}"
    assert_file_not_exists "${output_file}"

    exit_code=0
    output="$(command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" $'two\nlines' "${output_file}" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "must not contain line breaks" "${output}"
    assert_file_not_exists "${output_file}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_stamp_text_config_of_earlier_versions()
{
    local exit_code=0
    local output
    local -r output_file="${TEST_HOME}/stamped.pdf"

    # config with a font file (TrueType fonts are not supported anymore): warning, the default font is used
    write_config \
        "stamp.text.font.file=${ROOT_DIR}/tests/_data/DejaVuSans-Bold.ttf" \
        "stamp.text.font.size=22" \
        'stamp.text.font.color="#DC143C"'

    output="$(command_stamp_text "${ROOT_DIR}/tests/_data/pages.pdf" "Paid" "${output_file}" 2>&1)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "stamp.text.font.file is not supported anymore" "${output}"
    assert_contains "TrueType fonts can not be used" "${output}"
    assert_same "1 Paid" "$(page_words "${output_file}" 1)"
}
