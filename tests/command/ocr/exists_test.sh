#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/ocr/exists.sh"

    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR" || exit 1
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "$TEST_DIR"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_exists()
{
    local exit_code=0
    local output

    output="$(command_ocr_exists "${ROOT_DIR}/tests/_data/pages.pdf")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "true" "${output}"

    output="$(command_ocr_exists "${ROOT_DIR}/tests/_data/no-ocr.pdf")" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "false" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_exists_input_file_not_existing()
{
    local exit_code=0
    local output

    output="$(command_ocr_exists "${ROOT_DIR}/tests/_data/unknown-file.pdf")" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_ocr_exists_scan_with_annotation()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/tests/_helpers/pdf.sh"

    local dir
    dir="$(mktemp -d)"
    add_free_text_annotation "${ROOT_DIR}/tests/_data/no-ocr.pdf" "${dir}/scan.pdf" "Approved"
    add_free_text_annotation "${ROOT_DIR}/tests/_data/pages.pdf" "${dir}/text.pdf" "Approved"

    local exit_code=0 output
    output="$(command_ocr_exists "${dir}/scan.pdf")" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "false" "${output}"

    # text of the page is still found
    exit_code=0
    output="$(command_ocr_exists "${dir}/text.pdf")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "true" "${output}"

    rm -rf -- "${dir}"
}
