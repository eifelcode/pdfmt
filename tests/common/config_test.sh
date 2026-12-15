#!/usr/bin/env bash
# shellcheck disable=SC2034     # PDFMT_OPTIONS is used by options.sh and config.sh

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_HOME="/tmp/bashunit_config_test_$$"
    export HOME="${TEST_HOME}"

    mkdir -p "${HOME}/.config/pdfmt"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_HOME}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_get_value()
{
    local config_file="${HOME}/.config/pdfmt/test.conf"

    cat > "${config_file}" <<EOF
test.value=hello world
test.number=123
test.color="#DC143C"
EOF

    assert_same "hello world" "$(_config_get_value "${config_file}" "test.value")"
    assert_same "123" "$(_config_get_value "${config_file}" "test.number")"
    assert_same "#DC143C" "$(_config_get_value "${config_file}" "test.color")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_get_value_missing_key_or_file()
{
    local config_file="${HOME}/.config/pdfmt/test.conf"
    echo "test.value=1" > "${config_file}"

    local exit_code=0
    local output
    output="$(set -euo pipefail; _config_get_value "${config_file}" "test.unknown")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "" "${output}"

    exit_code=0
    output="$(set -euo pipefail; _config_get_value "${config_file}" "test.unknown" "fallback")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "fallback" "${output}"

    exit_code=0
    output="$(set -euo pipefail; _config_get_value "${HOME}/does-not-exist.conf" "test.value" "fallback")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "fallback" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_get_value_exact_key_match()
{
    local config_file="${HOME}/.config/pdfmt/test.conf"

    cat > "${config_file}" <<EOF
# test.value=commented
testXvalue=regex-match
test.value.other=prefix-match
test.value=first
test.value=last
EOF

    assert_same "last" "$(_config_get_value "${config_file}" "test.value")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_get_value_quotes_and_whitespace()
{
    local config_file="${HOME}/.config/pdfmt/test.conf"

    cat > "${config_file}" <<EOF
test.spaces =   padded value
test.double="/path/with space/font.ttf"
test.single='single quoted'
test.inner=it's "fine"
test.equals=a=b=c
test.crlf=windows$(printf '\r')
test.empty=
EOF

    assert_same "padded value" "$(_config_get_value "${config_file}" "test.spaces")"
    assert_same "/path/with space/font.ttf" "$(_config_get_value "${config_file}" "test.double")"
    assert_same "single quoted" "$(_config_get_value "${config_file}" "test.single")"
    assert_same "it's \"fine\"" "$(_config_get_value "${config_file}" "test.inner")"
    assert_same "a=b=c" "$(_config_get_value "${config_file}" "test.equals")"
    assert_same "windows" "$(_config_get_value "${config_file}" "test.crlf")"
    assert_same "" "$(_config_get_value "${config_file}" "test.empty")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_with_incomplete_config()
{
    echo "scan.device=only-device" > "${HOME}/.config/pdfmt/scan.conf"

    local exit_code=0
    (set -euo pipefail; _config_load_scan) || exit_code=$?
    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_get_value_option_wins_over_the_config_file()
{
    local config_file="${HOME}/.config/pdfmt/test.conf"
    echo "test.value=from file" > "${config_file}"

    PDFMT_OPTIONS=()
    assert_same "from file" "$(_config_get_value "${config_file}" "test.value")"

    # an option of this call wins over the file, over the default and works without a file
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["test.value"]="from option"
    assert_same "from option" "$(_config_get_value "${config_file}" "test.value" "default")"
    assert_same "from option" "$(_config_get_value "${HOME}/does-not-exist.conf" "test.value" "default")"

    # also an empty value
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["test.value"]=""
    assert_same "" "$(_config_get_value "${config_file}" "test.value" "default")"

    # other keys are not affected
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["test.other"]="x"
    assert_same "from file" "$(_config_get_value "${config_file}" "test.value")"

    PDFMT_OPTIONS=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_scan_with_options()
{
    cat > "${HOME}/.config/pdfmt/scan.conf" <<EOF
scan.device=test:scanner
scan.source.adf=ADF
scan.source.flatbed=Flatbed
scan.resolution=300
scan.mode=Color
scan.paper.format=A4
EOF

    PDFMT_OPTIONS=(); PDFMT_OPTIONS["scan.paper.format"]="A3"; PDFMT_OPTIONS["scan.resolution"]="600"
    _config_load_scan
    PDFMT_OPTIONS=()

    assert_same "A3" "${SCAN_PAPER_FORMAT}"
    assert_same "600" "${SCAN_RESOLUTION}"
    assert_same "Color" "${SCAN_MODE}"
    assert_same "test:scanner" "${SCAN_DEVICE}"

    # the config file itself is not changed
    assert_contains "scan.paper.format=A4" "$(cat "${HOME}/.config/pdfmt/scan.conf")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_scan()
{
    cat > "${HOME}/.config/pdfmt/scan.conf" <<EOF
scan.device=test:scanner
scan.source.adf=TestADF
scan.source.flatbed=TestFlatbed
scan.resolution=600
scan.mode=Gray
scan.paper.format=A5
EOF

    _config_load_scan

    assert_same "test:scanner" "${SCAN_DEVICE}"
    assert_same "TestADF" "${SCAN_SOURCE_ADF}"
    assert_same "TestFlatbed" "${SCAN_SOURCE_FLATBED}"
    assert_same "600" "${SCAN_RESOLUTION}"
    assert_same "Gray" "${SCAN_MODE}"
    assert_same "A5" "${SCAN_PAPER_FORMAT}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_stamp_text()
{
    cat > "${HOME}/.config/pdfmt/stamp_text.conf" <<EOF
stamp.text.font=Times-Italic
stamp.text.font.size=42
stamp.text.font.color="#00FF00"
stamp.text.position=bottomleft
stamp.text.margin=12.5
stamp.text.shadow=no
EOF

    _config_load_stamp_text

    assert_same "Times-Italic" "${STAMP_TEXT_FONT}"
    assert_same "42" "${STAMP_TEXT_FONT_SIZE}"
    assert_same "#00FF00" "${STAMP_TEXT_FONT_COLOR}"
    assert_same "bottomleft" "${STAMP_TEXT_POSITION}"
    assert_same "12.5" "${STAMP_TEXT_MARGIN}"
    assert_same "no" "${STAMP_TEXT_SHADOW}"
    assert_same "no" "${STAMP_TEXT_FONT_FILE_CONFIGURED}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_stamp_text_defaults_and_earlier_versions()
{
    # config of an earlier version: the new settings get their defaults, the font file is noticed
    cat > "${HOME}/.config/pdfmt/stamp_text.conf" <<EOF
stamp.text.font.file=/tmp/test-font.ttf
stamp.text.font.size=30
EOF

    _config_load_stamp_text

    assert_same "Helvetica-Bold" "${STAMP_TEXT_FONT}"
    assert_same "30" "${STAMP_TEXT_FONT_SIZE}"
    assert_same "#DC143C" "${STAMP_TEXT_FONT_COLOR}"
    assert_same "topright" "${STAMP_TEXT_POSITION}"
    assert_same "40" "${STAMP_TEXT_MARGIN}"
    assert_same "yes" "${STAMP_TEXT_SHADOW}"
    assert_same "yes" "${STAMP_TEXT_FONT_FILE_CONFIGURED}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_stamp_text_creates_documented_config()
{
    rm -f "${HOME}/.config/pdfmt/stamp_text.conf"

    _config_load_stamp_text

    local -r config="$(cat "${HOME}/.config/pdfmt/stamp_text.conf")"

    # the defaults are used
    assert_same "Helvetica-Bold" "${STAMP_TEXT_FONT}"
    assert_same "22" "${STAMP_TEXT_FONT_SIZE}"
    assert_same "#DC143C" "${STAMP_TEXT_FONT_COLOR}"
    assert_same "topright" "${STAMP_TEXT_POSITION}"
    assert_same "40" "${STAMP_TEXT_MARGIN}"
    assert_same "yes" "${STAMP_TEXT_SHADOW}"
    assert_same "no" "${STAMP_TEXT_FONT_FILE_CONFIGURED}"

    # the config lists all possible fonts and says that TrueType fonts are not possible
    local font
    for font in "${FONT_NAMES[@]}"; do
        assert_contains "${font}" "${config}"
    done
    assert_contains "TrueType fonts (TTF) and other font files are NOT possible" "${config}"
    assert_contains "topleft, topright, bottomleft, bottomright or center" "${config}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_has_key()
{
    local -r config_file="${HOME}/.config/pdfmt/test.conf"
    cat > "${config_file}" <<EOF
# test.commented=1
test.value=1
test.empty=
  test.spaces  =  x
test.value.other=2
EOF

    assert_same "0" "$(_config_has_key "${config_file}" "test.value"; echo $?)"
    assert_same "0" "$(_config_has_key "${config_file}" "test.empty"; echo $?)"
    assert_same "0" "$(_config_has_key "${config_file}" "test.spaces"; echo $?)"

    # comments, other keys, keys that only start the same, a missing file
    assert_same "1" "$(_config_has_key "${config_file}" "test.commented"; echo $?)"
    assert_same "1" "$(_config_has_key "${config_file}" "test.val"; echo $?)"
    assert_same "1" "$(_config_has_key "${config_file}" "unknown"; echo $?)"
    assert_same "1" "$(_config_has_key "${HOME}/does-not-exist.conf" "test.value"; echo $?)"

    # options of this call are not considered
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["test.other"]="x"
    assert_same "1" "$(_config_has_key "${config_file}" "test.other"; echo $?)"
    PDFMT_OPTIONS=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_config_load_ocr()
{
    cat > "${HOME}/.config/pdfmt/ocr.conf" <<EOF
ocr.language=foo
ocr.plugin=bar
EOF

    _config_load_ocr

    assert_same "foo" "${OCR_LANGUAGE}"
    assert_same "bar" "${OCR_PLUGIN}"
}
