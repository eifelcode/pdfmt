#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}"
    cd "${TEST_DIR}" || exit 1

    unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
    PDFMT_OPTIONS=()
    PDF_PASSWORD=""
    PDF_WORK_DIR=""
    PDF_NEW_OWNER_PASSWORD=""
    PDF_NEW_USER_PASSWORD=""

    function _pdf_password_can_prompt() { return 1; }
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    unset PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
    [[ -z "${PDF_WORK_DIR}" ]] || rm -rf -- "${PDF_WORK_DIR}"
    PDF_WORK_DIR=""
    PDFMT_OPTIONS=()

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/pdf_protection.sh"
    rm -rf -- "${TEST_DIR}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_assert_permissions()
{
    local value
    for value in all none print copy modify annotate form assemble print,copy assemble,form,print; do
        assert_same "0" "$(_pdf_security_assert_permissions "${value}"; echo $?)" "'${value}'"
    done

    for value in "" "," "print," ",print" "print copy" "print,,copy" "fly" "print,fly" "all,print" "none,copy" "PRINT"; do
        assert_same "1" "$(_pdf_security_assert_permissions "${value}" 2>/dev/null; echo $?)" "'${value}'"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_password_nothing_given()
{
    assert_same "" "$(_pdf_security_read_new_password owner)"
    assert_same "" "$(_pdf_security_read_new_password user)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_password_environment()
{
    export PDFMT_OWNER_PASSWORD="boss" PDFMT_USER_PASSWORD="client"

    assert_same "boss" "$(_pdf_security_read_new_password owner)"
    assert_same "client" "$(_pdf_security_read_new_password user)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_password_empty_variable()
{
    export PDFMT_USER_PASSWORD=""

    local exit_code=0 output
    output="$(_pdf_security_read_new_password user 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: The environment variable PDFMT_USER_PASSWORD is set, but empty" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_password_file_wins()
{
    printf 'from-file\r\n' > owner.txt
    export PDFMT_OWNER_PASSWORD="from-environment"
    PDFMT_OPTIONS["owner-password-file"]="owner.txt"

    assert_same "from-file" "$(_pdf_security_read_new_password owner)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_password_bad_files()
{
    local exit_code=0 output

    PDFMT_OPTIONS["user-password-file"]="missing.txt"
    output="$(_pdf_security_read_new_password user 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password file can not be read: missing.txt" "${output}"

    : > empty.txt
    PDFMT_OPTIONS["user-password-file"]="empty.txt"
    exit_code=0
    output="$(_pdf_security_read_new_password user 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password file is empty: empty.txt" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_ask_new_password()
{
    function _pdf_password_prompt_text() { echo "secret"; }
    assert_same "secret" "$(_pdf_security_ask_new_password "New password")"

    function _pdf_password_prompt_text() { echo ""; }
    assert_same "" "$(_pdf_security_ask_new_password "New password")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_ask_new_password_typo()
{
    function _pdf_password_prompt_text()
    {
        if [[ "$1" == "Repeat: " ]]; then echo "secert"; else echo "secret"; fi
    }

    local exit_code=0 output
    output="$(_pdf_security_ask_new_password "New password" 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: The passwords do not match. Nothing has been written." "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_passwords()
{
    export PDFMT_OWNER_PASSWORD="boss" PDFMT_USER_PASSWORD="client"
    _pdf_security_read_new_passwords

    assert_same "boss client" "${PDF_NEW_OWNER_PASSWORD} ${PDF_NEW_USER_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_passwords_owner_is_required()
{
    local exit_code=0 output
    output="$(_pdf_security_read_new_passwords 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "No owner password given" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_passwords_have_to_differ()
{
    export PDFMT_OWNER_PASSWORD="same" PDFMT_USER_PASSWORD="same"

    local exit_code=0 output
    output="$(_pdf_security_read_new_passwords 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "have to differ" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_passwords_ask_needs_a_terminal()
{
    PDFMT_OPTIONS["ask"]="true"

    local exit_code=0 output
    output="$(_pdf_security_read_new_passwords 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: --ask needs a terminal" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_read_new_passwords_ask_is_not_combined()
{
    PDFMT_OPTIONS["ask"]="true"
    export PDFMT_OWNER_PASSWORD="boss"

    local exit_code=0 output
    output="$(_pdf_security_read_new_passwords 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "--ask can not be combined" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_encrypt_every_combination_of_permissions()
{
    _pdf_work_dir_create
    PDF_NEW_OWNER_PASSWORD="boss"

    local mask index list actual
    for (( mask=0; mask<64; mask++ )); do
        list=""
        for index in 0 1 2 3 4 5; do
            (( mask & (1 << index) )) && list+="${list:+,}${PDF_PERMISSIONS[index]}"
        done

        _pdf_security_encrypt "${ROOT_DIR}/tests/_data/pages.pdf" out.pdf "${list:-none}"

        actual="$(qpdf --json=2 --json-key=encrypt out.pdf | jq -r '.encrypt.capabilities
            | [["print", .printhigh], ["copy", .extract], ["modify", .modifyother], ["annotate", .modifyannotations], ["form", .modifyforms], ["assemble", .modifyassembly]]
            | map(select(.[1]) | .[0]) | join(",")')"
        assert_same "${list}" "${actual}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_encrypt_special_characters_in_passwords()
{
    _pdf_work_dir_create

    local password
    for password in "-- @file" ' "quoted" \back ' "äöü €"; do
        PDF_NEW_OWNER_PASSWORD="boss"
        PDF_NEW_USER_PASSWORD="${password}"
        _pdf_security_encrypt "${ROOT_DIR}/tests/_data/pages.pdf" out.pdf all

        assert_same "0" "$(_pdf_password_opens out.pdf "${password}"; echo $?)" "[${password}]"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_encrypt_passwords_are_no_arguments()
{
    _pdf_work_dir_create
    PDF_NEW_OWNER_PASSWORD="owner-s3cret"
    PDF_NEW_USER_PASSWORD="user-s3cret"

    function qpdf() { printf '%s\n' "$*" >> "${TEST_DIR}/args"; command qpdf "$@"; }
    function jq() { printf '%s\n' "$*" >> "${TEST_DIR}/args"; command jq "$@"; }
    _pdf_security_encrypt "${ROOT_DIR}/tests/_data/pages.pdf" out.pdf all
    unset -f qpdf jq

    assert_file_exists out.pdf
    assert_not_contains "s3cret" "$(cat args)"
    assert_file_not_exists "${PDF_WORK_DIR}/job.json"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_encrypt_failure_writes_nothing()
{
    _pdf_work_dir_create
    PDF_NEW_OWNER_PASSWORD="boss"
    echo "not a pdf" > broken.pdf
    echo "old content" > out.pdf

    local exit_code=0 output
    output="$(_pdf_security_encrypt broken.pdf out.pdf all 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "Unable to protect the output file 'out.pdf'" "${output}"
    assert_same "old content" "$(cat out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_show()
{
    qpdf --allow-weak-crypto --encrypt "" owner 128 --use-aes=y -- "${ROOT_DIR}/tests/_data/pages.pdf" aes128.pdf
    qpdf --encrypt "" owner 256 --print=low -- "${ROOT_DIR}/tests/_data/pages.pdf" low.pdf

    assert_contains "AES-128 (outdated)" "$(_pdf_security_show aes128.pdf)"
    assert_contains "print          low resolution only" "$(_pdf_security_show low.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_security_files_for_qpdf_have_an_extension_that_apparmor_allows()
{
    # see test_pdf_files_for_qpdf_have_an_extension_that_apparmor_allows in pdf_protection_test.sh
    command qpdf --encrypt user owner 256 -- "${ROOT_DIR}/tests/_data/pages.pdf" protected.pdf

    function qpdf()
    {
        local argument
        for argument in "$@"; do
            case "${argument}" in
                --password-file=*|--job-json-file=*|--update-from-json=*|--copy-encryption=*) echo "${argument#*=}" ;;
                @*) echo "${argument#@}" ;;
            esac
        done >> "${TEST_DIR}/qpdf.files"

        command qpdf "$@"
    }

    export PDFMT_PASSWORD="user"
    _pdf_security_show protected.pdf > /dev/null
    PDF_NEW_OWNER_PASSWORD="boss"
    _pdf_security_encrypt "${ROOT_DIR}/tests/_data/pages.pdf" out.pdf all
    unset -f qpdf
    unset PDFMT_PASSWORD

    local file
    local -i checked=0
    while IFS= read -r file; do
        checked+=1
        assert_matches '\.(pdf|qdf|json)$' "${file}"
    done < qpdf.files

    assert_greater_than "3" "${checked}"
}
