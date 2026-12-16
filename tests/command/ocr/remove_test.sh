#!/usr/bin/env bash
# shellcheck disable=SC2034     # the globals are used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/ocr/remove.sh"

    TEST_DIR="$(mktemp -d)"
    cd "${TEST_DIR}" || exit 1

    PDF_WORK_DIR=""
    FILES_TO_CLEANUP=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    [[ -z "${PDF_WORK_DIR}" ]] || rm -rf -- "${PDF_WORK_DIR}"
    PDF_WORK_DIR=""
    FILES_TO_CLEANUP=()
    rm -rf -- "${TEST_DIR}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_remove()
{
    ocrmypdf -q "${ROOT_DIR}/tests/_data/no-ocr.pdf" ocr.pdf

    local exit_code=0 output
    output="$(command_ocr_remove ocr.pdf output.pdf 2>&1)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "" "${output}"
    assert_same "" "$(pdftotext output.pdf - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_remove_without_ocr_layer()
{
    local -r input_file="${ROOT_DIR}/tests/_data/pages.pdf"

    local exit_code=0 output
    output="$(command_ocr_remove "${input_file}" output.pdf 2>&1)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "No OCR text layer of OCRmyPDF or Tesseract found" "${output}"
    assert_same "$(cksum < "${input_file}")" "$(cksum < output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_remove_input_file_not_existing()
{
    local exit_code=0
    command_ocr_remove unknown-file.pdf output.pdf > /dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_remove_failure()
{
    function _pdf_ocr_remove() { return 1; }

    local exit_code=0
    command_ocr_remove "${ROOT_DIR}/tests/_data/pages.pdf" output.pdf || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}
