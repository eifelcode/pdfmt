#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/security/remove.sh"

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
function test_command_security_remove()
{
    export PDFMT_PASSWORD="user"
    command_security_remove protected.pdf out.pdf

    assert_same "false" "$(qpdf --json=2 --json-key=encrypt out.pdf | jq '.encrypt.encrypted')"
    assert_same "12345678" "$(pdftotext out.pdf - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_remove_restrictions_without_a_password()
{
    command_security_remove restricted.pdf out.pdf

    assert_same "false" "$(qpdf --json=2 --json-key=encrypt out.pdf | jq '.encrypt.encrypted')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_remove_outdated_encryption()
{
    qpdf --allow-weak-crypto --encrypt "" owner 128 --use-aes=n -- plain.pdf rc4.pdf
    command_security_remove rc4.pdf out.pdf

    assert_same "false" "$(qpdf --json=2 --json-key=encrypt out.pdf | jq '.encrypt.encrypted')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_remove_without_the_password()
{
    local exit_code=0 output
    output="$(command_security_remove protected.pdf out.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "is protected with a password" "${output}"
    assert_file_not_exists out.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_remove_output_already_exists()
{
    echo "foobar" > out.pdf

    local exit_code=0
    command_security_remove restricted.pdf out.pdf 2>/dev/null || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "foobar" "$(cat out.pdf)"
}
