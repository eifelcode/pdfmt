#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/security/set.sh"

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
function test_command_security_set_permissions()
{
    export PDFMT_OWNER_PASSWORD="boss"
    command_security_set plain.pdf out.pdf print,form

    local output
    output="$(_pdf_security_show out.pdf)"

    assert_contains "Encryption:      AES-256" "${output}"
    assert_contains "User password:   no" "${output}"
    assert_contains "print          yes" "${output}"
    assert_contains "copy           no" "${output}"
    assert_contains "modify         no" "${output}"
    assert_contains "annotate       no" "${output}"
    assert_contains "form           yes" "${output}"
    assert_contains "assemble       no" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_both_passwords()
{
    export PDFMT_OWNER_PASSWORD="boss" PDFMT_USER_PASSWORD="client"
    command_security_set plain.pdf out.pdf all

    assert_contains "Supplied password is user password" "$(qpdf --password=client --show-encryption out.pdf)"
    assert_contains "Supplied password is owner password" "$(qpdf --password=boss --show-encryption out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_replaces_the_old_protection()
{
    export PDFMT_PASSWORD="user" PDFMT_OWNER_PASSWORD="boss"
    command_security_set protected.pdf out.pdf print

    # the old user password is gone, printing is allowed now
    local output
    output="$(qpdf --show-encryption out.pdf)"
    assert_contains "Supplied password is user password" "${output}"
    assert_contains "print high resolution: allowed" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_upgrades_outdated_encryption()
{
    qpdf --allow-weak-crypto --encrypt "" owner 128 --use-aes=n -- plain.pdf rc4.pdf

    export PDFMT_OWNER_PASSWORD="boss"
    command_security_set rc4.pdf out.pdf all

    assert_contains "AES-256" "$(_pdf_security_show out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_password_files()
{
    echo "boss" > owner.txt
    echo "client" > user.txt
    PDFMT_OPTIONS["owner-password-file"]="owner.txt"
    PDFMT_OPTIONS["user-password-file"]="user.txt"

    command_security_set plain.pdf out.pdf none

    assert_contains "Supplied password is user password" "$(qpdf --password=client --show-encryption out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_without_owner_password()
{
    export PDFMT_USER_PASSWORD="client"

    local exit_code=0 output
    output="$(command_security_set plain.pdf out.pdf all 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "No owner password given" "${output}"
    assert_file_not_exists out.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_invalid_permissions()
{
    export PDFMT_OWNER_PASSWORD="boss"

    local exit_code=0 output
    output="$(command_security_set plain.pdf out.pdf print,fly 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "Invalid permissions 'print,fly'" "${output}"
    assert_file_not_exists out.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_ask()
{
    PDFMT_OPTIONS["ask"]="true"
    function _pdf_password_can_prompt() { return 0; }
    function _pdf_password_prompt_text()
    {
        case "$1" in
            "New user password"*) echo "client"; touch user-asked ;;
            "Repeat: ") if [[ -f user-asked ]]; then echo "client"; else echo "boss"; fi ;;
            *) echo "boss" ;;
        esac
    }

    command_security_set plain.pdf out.pdf all

    assert_contains "Supplied password is user password" "$(qpdf --password=client --show-encryption out.pdf)"
    assert_contains "Supplied password is owner password" "$(qpdf --password=boss --show-encryption out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_security_set_without_the_password_of_the_input_file()
{
    export PDFMT_OWNER_PASSWORD="boss"

    local exit_code=0 output
    output="$(command_security_set protected.pdf out.pdf all 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "is protected with a password" "${output}"
    assert_file_not_exists out.pdf
}
