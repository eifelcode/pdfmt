#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    local file
    for file in "$ROOT_DIR"/sources/command/rotate/*.sh; do
        # shellcheck disable=SC1090
        source "${file}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate()
{
    local exit_code=0
    local output

    output=$(command_rotate "") || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_contains "pdfmt rotate <command>" "${output}"

    output=$(command_rotate help) || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_contains "pdfmt rotate <command>" "${output}"

    local subcommand
    for subcommand in all even odd range; do
        output=$(command_rotate "${subcommand}") || exit_code=$?
        assert_same "0" "${exit_code}"
        assert_contains "pdfmt rotate ${subcommand}" "${output}"
    done

    output=$(command_rotate foobar 2>&1) || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: Unknown command 'foobar'" "${output}"
}
