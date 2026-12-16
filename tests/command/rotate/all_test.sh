#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/rotate/all.sh"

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
function test_command_rotate_all_90()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 90 output.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "90 90 90 90 90 90 90 90" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_180()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 180 output.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "180 180 180 180 180 180 180 180" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_270()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 270 output.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "270 270 270 270 270 270 270 270" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_counterclockwise()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" -90 output.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "270 270 270 270 270 270 270 270" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_with_invalid_angle()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 45 output.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_with_not_existing_file()
{
    local exit_code=0

    command_rotate_all "${ROOT_DIR}/tests/_data/unknown-file.pdf" 90 output.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_file_not_exists output.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_adds_to_the_current_rotation()
{
    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 90 once.pdf
    command_rotate_all once.pdf 180 output.pdf

    assert_same "270 270 270 270 270 270 270 270" "$(rotations_of output.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_all_keeps_the_content()
{
    command_rotate_all "${ROOT_DIR}/tests/_data/pages.pdf" 180 output.pdf

    assert_same "12345678" "$(pdftotext output.pdf - | tr -d '[:space:]')"
}
