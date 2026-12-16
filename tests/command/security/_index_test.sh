#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    local file
    for file in "$ROOT_DIR"/sources/command/security/*.sh; do
        # shellcheck disable=SC1090
        source "${file}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security()
{
    local exit_code=0
    local output

    output=$(command_security "") || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_contains "pdfmt security <command>" "${output}"

    output=$(command_security help) || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_contains "pdfmt security <command>" "${output}"

    local subcommand
    for subcommand in remove set show; do
        output=$(command_security "${subcommand}") || exit_code=$?
        assert_same "0" "${exit_code}"
        assert_contains "pdfmt security ${subcommand}" "${output}"
    done

    output=$(command_security foobar 2>&1) || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: Unknown command 'foobar'" "${output}"
}
