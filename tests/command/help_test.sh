#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/help.sh"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    :
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_help()
{
    local exit_code=0
    local output

    output=$(command_help) || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "Usage:" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_help_lists_the_options()
{
    local output
    output="$(command_help)"

    assert_contains "Options (override the settings of the config file for this call):" "${output}"
    assert_contains "  --scan.paper.format=<value>" "${output}"
    assert_contains "  --workflow.paths=<value>" "${output}"
    assert_contains "Everything behind a single -- is no option anymore" "${output}"
    assert_contains "Scanner device (see: scanimage -L)" "${output}"
    assert_contains "pdfmt scan adf output.pdf --scan.paper.format=A3" "${output}"

    # every setting that can be overridden is listed
    local key
    for key in "${OPTION_CONFIG_KEYS[@]}"; do
        assert_contains "  --${key}=<value>" "${output}"
    done
}
