#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/rotate/help.sh"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_rotate_help()
{
    local exit_code=0
    local output

    output=$(command_rotate_help) || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "Usage:" "${output}"
}
