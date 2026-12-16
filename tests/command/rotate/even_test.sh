#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/rotate/even.sh"

    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR" || exit 1
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "$TEST_DIR"
}

# Prints the rotation of every page of the given PDF, e.g. "0 90 0"
function rotations_of()
{
    _pdf_get_page_geometry "$1" | awk '{ print $5 }' | tr '\n' ' ' | sed 's/ $//'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_even()
{
    local exit_code=0

    command_rotate_even "${ROOT_DIR}/tests/_data/pages.pdf" 90 output.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "0 90 0 90 0 90 0 90" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_even_with_invalid_angle()
{
    local exit_code=0

    command_rotate_even "${ROOT_DIR}/tests/_data/pages.pdf" abc output.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_even_with_not_existing_file()
{
    local exit_code=0

    command_rotate_even "${ROOT_DIR}/tests/_data/unknown-file.pdf" 90 output.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_even_with_a_single_page()
{
    _pdf_select_pages "${ROOT_DIR}/tests/_data/pages.pdf" single.pdf 1

    local exit_code=0
    local output
    output="$(command_rotate_even single.pdf 90 output.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "There are no even pages to rotate" "${output}"
    assert_file_not_exists output.pdf
}
