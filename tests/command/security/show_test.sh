#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/security/show.sh"

    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR" || exit 1

    cp "${ROOT_DIR}/tests/_data/pages.pdf" plain.pdf
    qpdf --encrypt user owner 256 --print=none -- plain.pdf protected.pdf
    qpdf --encrypt "" owner 256 --print=none -- plain.pdf restricted.pdf

    unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
    PDFMT_OPTIONS=()
    ASSERTED_FILES=()
    PDF_PASSWORD=""

    function _pdf_password_can_prompt() { return 1; }
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    unset PDFMT_PASSWORD PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
    PDFMT_OPTIONS=()
    ASSERTED_FILES=()

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/pdf_protection.sh"
    rm -rf -- "$TEST_DIR"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_show_plain_file()
{
    local output
    output="$(command_security_show plain.pdf)"

    assert_contains "Encryption:      none" "${output}"
    assert_contains "User password:   no" "${output}"
    assert_contains "print          yes" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_show_restricted_file()
{
    local output
    output="$(command_security_show restricted.pdf)"

    assert_contains "Encryption:      AES-256" "${output}"
    assert_contains "User password:   no" "${output}"
    assert_contains "print          no" "${output}"
    assert_contains "copy           yes" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_show_protected_file()
{
    export PDFMT_PASSWORD="user"

    local output
    output="$(command_security_show protected.pdf)"

    assert_contains "User password:   yes (needed to open)" "${output}"
    assert_contains "print          no" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_show_without_the_password()
{
    local exit_code=0 output
    output="$(command_security_show protected.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "is protected with a password" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_show_input_file_not_existing()
{
    local exit_code=0
    command_security_show missing.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
}
