#!/usr/bin/env bash
# shellcheck disable=SC2034     # PDFMT_OPTIONS is used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    local file
    for file in "${ROOT_DIR}"/sources/command/scan/*.sh; do
        # shellcheck disable=SC1090
        source "${file}"
    done

    export TEST_HOME="/tmp/bashunit_test_$$"
    export HOME="${TEST_HOME}"
    mkdir -p "${TEST_HOME}/.config/pdfmt" "${TEST_HOME}/bin"

    cat > "${TEST_HOME}/.config/pdfmt/scan.conf" <<CONF
scan.device=test:scanner
scan.source.adf=ADF
scan.source.flatbed=Flatbed
scan.resolution=300
scan.mode=Color
scan.paper.format=A4
CONF

    # a scanner that records how it is called and delivers one page
    cat > "${TEST_HOME}/bin/scanimage" <<FAKE
#!/usr/bin/env bash
echo "\$*" >> "${TEST_HOME}/scanimage.args"

for argument in "\$@"; do
    if [[ "\$argument" == --batch=* ]]; then
        output_file="\${argument#--batch=}"
        cp "${ROOT_DIR}/tests/_data/scan.png" "\${output_file//%03d/001}"
        exit 0
    fi
done

cat "${ROOT_DIR}/tests/_data/scan.png"
FAKE
    chmod +x "${TEST_HOME}/bin/scanimage"

    export PATH="${TEST_HOME}/bin:${PATH}"
    PDFMT_OPTIONS=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    PDFMT_OPTIONS=()
    rm -rf -- "${TEST_HOME}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_scan_flatbed_help()
{
    local exit_code=0
    local output

    # (the name of the command is the first argument)
    output="$(command_scan_flatbed flatbed)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "pdfmt scan flatbed <output file>" "${output}"
    assert_contains "--scan.source.flatbed=<value>" "${output}"
    assert_not_contains "--scan.source.adf=<value>" "${output}"
    assert_file_not_exists "${TEST_HOME}/scanimage.args"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_scan_flatbed()
{
    local exit_code=0

    command_scan_flatbed flatbed "${TEST_HOME}/output.pdf" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1" "$(_pdf_get_num_pages "${TEST_HOME}/output.pdf")"
    assert_contains "--source=Flatbed " "$(cat "${TEST_HOME}/scanimage.args")"
    assert_not_contains "--batch=" "$(cat "${TEST_HOME}/scanimage.args")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_scan_flatbed_source_option()
{
    local exit_code=0

    PDFMT_OPTIONS["scan.source.flatbed"]="Other Source"
    command_scan_flatbed flatbed "${TEST_HOME}/output.pdf" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "--source=Other Source " "$(cat "${TEST_HOME}/scanimage.args")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_scan_flatbed_output_already_exists()
{
    local exit_code=0

    echo "foobar" > "${TEST_HOME}/output.pdf"
    command_scan_flatbed flatbed "${TEST_HOME}/output.pdf" 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "foobar" "$(cat "${TEST_HOME}/output.pdf")"
    assert_file_not_exists "${TEST_HOME}/scanimage.args"
}
