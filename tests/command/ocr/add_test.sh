#!/usr/bin/env bash
# shellcheck disable=SC2034     # PDFMT_OPTIONS is used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/ocr/add.sh"

    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR" || exit 1

    export HOME="${TEST_DIR}"

    mkdir -p "${HOME}/.config/pdfmt"
    cat > "${HOME}/.config/pdfmt/ocr.conf" <<EOF
ocr.language=eng
ocr.plugin=
EOF
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "$TEST_DIR"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add()
{
    local exit_code=0
    local output

    output="$(command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf)" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "" "${output}"
    assert_same "output.pdf" "$(printf '%s\n' *)"
    assert_same "PDFwithnoOCR" "$(pdftotext output.pdf - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_input_file_not_existing()
{
    local exit_code=0
    local output

    output="$(command_ocr_add "${ROOT_DIR}/tests/_data/unknown-file.pdf" output.pdf)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "" "${output}"
    assert_not_same "output.pdf" "$(printf '%s\n' *)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_ocr_already_exists()
{
    local exit_code=0
    local output

    output="$(command_ocr_add "${ROOT_DIR}/tests/_data/pages.pdf" output.pdf)" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "" "${output}"
    assert_same "output.pdf" "$(printf '%s\n' *)"
    assert_same "$(pdftotext "${ROOT_DIR}/tests/_data/pages.pdf" -)" "$(pdftotext output.pdf -)"
}

# Creates an ocrmypdf that only records its arguments and copies the input to the output
function create_fake_ocrmypdf()
{
    mkdir -p "${TEST_DIR}/bin"
    cat > "${TEST_DIR}/bin/ocrmypdf" <<EOF2
#!/bin/bash
# Tesseract is built into OCRmyPDF, there is no plugin with this name
if [[ " \$* " == *" --plugin tesseract "* ]]; then
    exit 1
fi

# the check whether a plugin is installed
for argument in "\$@"; do
    if [[ "\${argument}" == "--help" ]]; then
        exit 0
    fi
done

echo "\$*" >> "${TEST_DIR}/ocrmypdf.args"
cp "\${@: -2:1}" "\${@: -1}"
EOF2
    chmod +x "${TEST_DIR}/bin/ocrmypdf"
}

# Writes the config file with the given language and plugin
function write_ocr_config()
{
    printf 'ocr.language=%s\nocr.plugin=%s\n' "${1}" "${2:-}" > "${HOME}/.config/pdfmt/ocr.conf"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_several_languages_with_tesseract()
{
    create_fake_ocrmypdf

    local language
    for language in "deu+eng" "eng+deu+fra" "chi_sim" "deu_frak+eng" "chi_sim+chi_tra"; do
        write_ocr_config "${language}"
        rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"

        local exit_code=0
        PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf || exit_code=$?

        assert_same "0" "${exit_code}" "${language}"
        assert_same "-l ${language} ${ROOT_DIR}/tests/_data/no-ocr.pdf output.pdf" "$(cat "${TEST_DIR}/ocrmypdf.args")" "${language}"
    done

    # "tesseract" as plugin is the same as no plugin
    write_ocr_config "deu+eng" "tesseract"
    rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"
    PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf
    assert_same "-l deu+eng ${ROOT_DIR}/tests/_data/no-ocr.pdf output.pdf" "$(cat "${TEST_DIR}/ocrmypdf.args")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_language_option()
{
    create_fake_ocrmypdf

    # the config says eng, the option of this call wins
    PDFMT_OPTIONS=(); PDFMT_OPTIONS["ocr.language"]="deu+eng"
    PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf
    PDFMT_OPTIONS=()

    assert_contains "-l deu+eng " "$(cat "${TEST_DIR}/ocrmypdf.args")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_invalid_languages()
{
    create_fake_ocrmypdf

    local language exit_code output
    for language in "DEU" "de" "deutsch" "deu+" "+eng" "deu++eng" "deu eng" "deu,eng" "deu+eng;ls" "../eng" "deu+EN" "_sim" "deu_" "1ab"; do
        write_ocr_config "${language}"
        rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"

        exit_code=0
        output="$(PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf 2>&1)" || exit_code=$?

        assert_same "1" "${exit_code}" "'${language}'"
        assert_contains "Invalid language format: ${language}" "${output}"
        assert_file_not_exists "${TEST_DIR}/ocrmypdf.args"
        assert_file_not_exists output.pdf
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_add_plugins_use_a_single_language()
{
    create_fake_ocrmypdf

    local plugin exit_code output
    for plugin in ocrmypdf_rapidocr ocrmypdf_easyocr; do
        # one language is fine ...
        write_ocr_config "deu" "${plugin}"
        rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"

        exit_code=0
        PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf || exit_code=$?
        assert_same "0" "${exit_code}" "${plugin}: single language"
        assert_same "-l deu --plugin ${plugin} ${ROOT_DIR}/tests/_data/no-ocr.pdf output.pdf" "$(cat "${TEST_DIR}/ocrmypdf.args")"

        # ... also with a script
        write_ocr_config "chi_sim" "${plugin}"
        rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"
        exit_code=0
        PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf || exit_code=$?
        assert_same "0" "${exit_code}" "${plugin}: language with script"

        # several languages are an error (the plugin would use only the first one) and ocrmypdf is not started
        write_ocr_config "deu+eng" "${plugin}"
        rm -f output.pdf "${TEST_DIR}/ocrmypdf.args"

        exit_code=0
        output="$(PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${plugin}: several languages"
        assert_contains "Several languages ('deu+eng') can only be used with Tesseract" "${output}"
        assert_contains "the plugin '${plugin}' uses a single language code" "${output}"
        assert_contains "Please check ~/.config/pdfmt/ocr.conf" "${output}"
        assert_file_not_exists "${TEST_DIR}/ocrmypdf.args"
        assert_file_not_exists output.pdf
    done

    # an invalid single language for a plugin
    write_ocr_config "DEU" "ocrmypdf_rapidocr"
    exit_code=0
    output="$(PATH="${TEST_DIR}/bin:${PATH}" command_ocr_add "${ROOT_DIR}/tests/_data/no-ocr.pdf" output.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Invalid language format: DEU" "${output}"
}
