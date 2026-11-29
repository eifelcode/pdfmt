#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_usage_without_arguments_is_a_help_request()
{
    local exit_code=0
    local stdout
    local stderr_file
    stderr_file="$(mktemp)"

    stdout="$(_usage 0 <<TEXT 2>"${stderr_file}"
Usage: pdfmt foo
TEXT
)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "Usage: pdfmt foo" "${stdout}"
    assert_same "" "$(cat "${stderr_file}")"
    rm -f "${stderr_file}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_usage_with_missing_arguments_is_an_error()
{
    local exit_code=0
    local stdout
    local stderr_file
    stderr_file="$(mktemp)"

    stdout="$(_usage 1 <<TEXT 2>"${stderr_file}"
Usage: pdfmt foo
TEXT
)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "" "${stdout}"
    assert_same "ERROR: Missing arguments"$'\n'"Usage: pdfmt foo" "$(cat "${stderr_file}")"
    rm -f "${stderr_file}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_usage_lists_the_options_of_the_command()
{
    local exit_code=0
    local stdout
    local stderr_file
    stderr_file="$(mktemp)"

    # help request: text and options on STDOUT
    stdout="$(_usage 0 scan.mode scan.resolution <<TEXT 2>"${stderr_file}"
Usage: pdfmt foo

TEXT
)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "Usage: pdfmt foo"$'\n'$'\n'"Options (override the settings of the config file for this call):"$'\n'"  --scan.mode=<value>        Scan mode: Lineart, Gray or Color"$'\n'"  --scan.resolution=<value>  Resolution in DPI, e.g. 300" "${stdout}"
    assert_same "" "$(cat "${stderr_file}")"

    # missing arguments: text and options on STDERR
    exit_code=0
    stdout="$(_usage 1 scan.mode <<TEXT 2>"${stderr_file}"
Usage: pdfmt foo
TEXT
)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "" "${stdout}"
    assert_contains "ERROR: Missing arguments" "$(cat "${stderr_file}")"
    assert_contains "  --scan.mode=<value>  Scan mode: Lineart, Gray or Color" "$(cat "${stderr_file}")"

    # an unknown option name is a programming error
    exit_code=0
    stdout="$(_usage 0 scan.papr.format <<TEXT 2>"${stderr_file}"
Usage: pdfmt foo
TEXT
)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Unknown option 'scan.papr.format'" "$(cat "${stderr_file}")"

    rm -f "${stderr_file}"
}

