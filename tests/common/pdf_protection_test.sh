#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}"
    cd "${TEST_DIR}" || exit 1

    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"
    qpdf --encrypt user owner 256 --print=none -- "${pages}" protected.pdf
    qpdf --encrypt "" owner 256 --print=none -- "${pages}" restricted.pdf
    cp "${pages}" plain.pdf

    unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE
    PDFMT_OPTIONS=()
    PDF_PASSWORD=""
    PDF_WORK_DIR=""
    PDF_PROTECTION_SOURCE=""
    PDF_PROTECTION_PASSWORD=""
    PDF_TTY="/dev/tty"

    # the tests never ask on the terminal
    function _pdf_password_can_prompt() { return 1; }
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    [[ -z "${PDF_WORK_DIR}" ]] || rm -rf -- "${PDF_WORK_DIR}"
    PDF_WORK_DIR=""
    PDFMT_OPTIONS=()
    unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/pdf_protection.sh"
    rm -rf -- "${TEST_DIR}"
}

# Exit code of qpdf --requires-password: 0 = a password is needed, 2 = not encrypted, 3 = opens without a password
function protection_of()
{
    local exit_code=0
    qpdf --requires-password "$1" || exit_code=$?
    echo "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_work_dir_create()
{
    _pdf_work_dir_create

    local -r first="${PDF_WORK_DIR}"
    assert_directory_exists "${first}"
    assert_contains "drwx------" "$(ls -ld "${first}")"
    assert_contains "${first}" "${FILES_TO_CLEANUP[*]}"

    # the directory is created once
    _pdf_work_dir_create
    assert_same "${first}" "${PDF_WORK_DIR}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_opens()
{
    _pdf_work_dir_create

    assert_same "0" "$(_pdf_password_opens protected.pdf "user"; echo $?)"
    assert_same "0" "$(_pdf_password_opens protected.pdf "owner"; echo $?)"
    assert_same "1" "$(_pdf_password_opens protected.pdf "wrong"; echo $?)"
    assert_same "1" "$(_pdf_password_opens protected.pdf ""; echo $?)"
    assert_same "0" "$(_pdf_password_opens restricted.pdf ""; echo $?)"

    # no file with the password is left behind
    assert_file_not_exists "${PDF_WORK_DIR}/${PDF_PASSWORD_FILE_NAME}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_is_never_an_argument_of_qpdf()
{
    local -r secret="s3cret-value"
    qpdf --encrypt "${secret}" owner 256 -- plain.pdf secret.pdf

    function qpdf()
    {
        printf '%s\n' "$*" >> "${TEST_DIR}/qpdf.args"
        command qpdf "$@"
    }

    export PDFMT_PASSWORD="${secret}"
    _pdf_open_inputs write secret.pdf
    _pdf_output_begin out.pdf
    _pdf_select_pages "${PDF_FILE}" "${PDF_OUTPUT}" 1
    _pdf_output_finish out.pdf
    unset -f qpdf

    assert_file_exists out.pdf
    assert_not_contains "${secret}" "$(cat qpdf.args)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_can_prompt()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/pdf_protection.sh"

    # never without a terminal
    PDF_TTY="${TEST_DIR}/no-such-terminal"
    assert_same "1" "$(_pdf_password_can_prompt 2>/dev/null; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prompt()
{
    printf '%s\n' " with spaces \\ " > terminal
    PDF_TTY="${TEST_DIR}/terminal"
    assert_same " with spaces \\ " "$(_pdf_password_prompt document.pdf 2>/dev/null)"

    # no input at all (Ctrl+D)
    : > terminal
    assert_same "1" "$(_pdf_password_prompt document.pdf >/dev/null 2>&1; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_without_password_needed()
{
    _pdf_work_dir_create

    export PDFMT_PASSWORD="something else"
    _pdf_password_find restricted.pdf
    assert_same "" "${PDF_PROTECTION_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_environment()
{
    _pdf_work_dir_create

    export PDFMT_PASSWORD="user"
    _pdf_password_find protected.pdf
    assert_same "user" "${PDF_PROTECTION_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_wrong_environment()
{
    _pdf_work_dir_create
    export PDFMT_PASSWORD="wrong"

    local exit_code=0 output
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password of PDFMT_PASSWORD does not open 'protected.pdf'" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_file_wins_over_environment()
{
    _pdf_work_dir_create

    printf 'user' > password.txt      # without a line break
    export PDFMT_PASSWORD="wrong"
    PDFMT_OPTIONS["password-file"]="password.txt"

    _pdf_password_find protected.pdf
    assert_same "user" "${PDF_PROTECTION_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_file_with_windows_line_break()
{
    _pdf_work_dir_create

    printf 'user\r\n' > password.txt
    PDFMT_OPTIONS["password-file"]="password.txt"

    _pdf_password_find protected.pdf
    assert_same "user" "${PDF_PROTECTION_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_bad_files()
{
    _pdf_work_dir_create

    local exit_code=0 output

    PDFMT_OPTIONS["password-file"]="missing.txt"
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password file can not be read: missing.txt" "${output}"

    : > empty.txt
    PDFMT_OPTIONS["password-file"]="empty.txt"
    exit_code=0
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password file is empty: empty.txt" "${output}"

    echo "wrong" > wrong.txt
    PDFMT_OPTIONS["password-file"]="wrong.txt"
    exit_code=0
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password of the file 'wrong.txt' does not open 'protected.pdf'" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_without_any_password()
{
    _pdf_work_dir_create

    local exit_code=0 output
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "'protected.pdf' is protected with a password" "${output}"
    assert_contains "PDFMT_PASSWORD" "${output}"
    assert_contains "--password-file=<file>" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_prompt()
{
    _pdf_work_dir_create

    function _pdf_password_can_prompt() { return 0; }
    function _pdf_password_prompt()
    {
        echo x >> "${TEST_DIR}/prompts"
        # a typo first
        if (( $(wc -l < "${TEST_DIR}/prompts") == 1 )); then echo "usr"; else echo "user"; fi
    }

    _pdf_password_find protected.pdf 2>/dev/null

    assert_same "user" "${PDF_PROTECTION_PASSWORD}"
    assert_same "2" "$(wc -l < prompts | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_prompt_three_attempts()
{
    _pdf_work_dir_create

    function _pdf_password_can_prompt() { return 0; }
    function _pdf_password_prompt()
    {
        echo x >> "${TEST_DIR}/prompts"
        echo "wrong"
    }

    local exit_code=0 output
    output="$(_pdf_password_find protected.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "Wrong password for 'protected.pdf'" "${output}"
    assert_same "3" "$(wc -l < prompts | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_find_reuses_the_password()
{
    _pdf_work_dir_create

    PDF_PASSWORD="user"
    _pdf_password_find protected.pdf

    assert_same "user" "${PDF_PROTECTION_PASSWORD}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_protection_describe()
{
    _pdf_work_dir_create

    local output
    output="$(_pdf_protection_describe protected.pdf "user")"

    assert_contains "R = 6" "${output}"
    assert_contains "print low resolution: not allowed" "${output}"
    assert_not_contains "password" "${output}"
    assert_same "${output}" "$(_pdf_protection_describe protected.pdf "owner")"
    assert_same "1" "$(_pdf_protection_describe protected.pdf "wrong" >/dev/null; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_plain_file()
{
    _pdf_open_inputs write plain.pdf

    assert_same "plain.pdf" "${PDF_FILE}"
    assert_same "" "${PDF_PROTECTION_SOURCE}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_protected_file()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf

    assert_same "${PDF_WORK_DIR}/input-1.pdf" "${PDF_FILE}"
    assert_same "2" "$(protection_of "${PDF_FILE}")"
    assert_same "protected.pdf" "${PDF_PROTECTION_SOURCE}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_read_remembers_no_protection()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs read protected.pdf

    assert_same "" "${PDF_PROTECTION_SOURCE}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_resets_the_previous_call()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    _pdf_open_inputs write plain.pdf

    assert_same "" "${PDF_PROTECTION_SOURCE}"
    assert_same "plain.pdf" "${PDF_FILES[*]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_protected_and_plain_file()
{
    export PDFMT_PASSWORD="user"

    # the output is protected, regardless of the position of the protected file
    _pdf_open_inputs write plain.pdf protected.pdf

    assert_same "plain.pdf" "${PDF_FILES[0]}"
    assert_same "${PDF_WORK_DIR}/input-2.pdf" "${PDF_FILES[1]}"
    assert_same "protected.pdf" "${PDF_PROTECTION_SOURCE}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_equally_protected_files()
{
    qpdf --encrypt user owner 256 --print=none -- plain.pdf second.pdf

    export PDFMT_PASSWORD="user"
    local exit_code=0
    _pdf_open_inputs write protected.pdf second.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_differently_protected_files()
{
    qpdf --encrypt user owner 256 -- plain.pdf other-permissions.pdf
    export PDFMT_PASSWORD="user"

    local other exit_code output
    for other in other-permissions.pdf restricted.pdf; do
        exit_code=0
        output="$(_pdf_open_inputs write protected.pdf "${other}" 2>&1)" || exit_code=$?

        assert_same "1" "${exit_code}" "${other}"
        assert_contains "'protected.pdf' and '${other}' are protected differently" "${output}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_open_inputs_outdated_encryption()
{
    qpdf --allow-weak-crypto --encrypt user owner 128 --use-aes=y -- plain.pdf aes128.pdf
    qpdf --allow-weak-crypto --encrypt user owner 128 --use-aes=n -- plain.pdf rc4.pdf
    export PDFMT_PASSWORD="user"

    local file exit_code output
    for file in aes128.pdf rc4.pdf; do
        exit_code=0
        output="$(_pdf_open_inputs write "${file}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${file}: write"
        assert_contains "'${file}' uses outdated encryption" "${output}"

        # reading is fine
        exit_code=0
        _pdf_open_inputs read "${file}" || exit_code=$?
        assert_same "0" "${exit_code}" "${file}: read"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_output_begin()
{
    _pdf_open_inputs write plain.pdf
    _pdf_output_begin out.pdf
    assert_same "out.pdf" "${PDF_OUTPUT}"

    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    _pdf_output_begin out.pdf
    assert_same "${PDF_WORK_DIR}/output.pdf" "${PDF_OUTPUT}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_output_finish()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    _pdf_output_begin out.pdf
    cp "${PDF_FILE}" "${PDF_OUTPUT}"

    assert_file_not_exists out.pdf
    _pdf_output_finish out.pdf
    assert_same "0" "$(protection_of out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_output_store_keeps_passwords_and_permissions()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    cp "${PDF_FILE}" result.pdf
    _pdf_output_store result.pdf out.pdf

    assert_file_not_exists result.pdf
    assert_contains "Supplied password is user password" "$(qpdf --password=user --show-encryption out.pdf)"
    assert_contains "Supplied password is owner password" "$(qpdf --password=owner --show-encryption out.pdf)"
    assert_contains "print low resolution: not allowed" "$(qpdf --password=user --show-encryption out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_output_store_writes_nothing_if_the_protection_fails()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    cp "${PDF_FILE}" result.pdf
    echo "old content" > out.pdf

    function _qpdf_run() { return 2; }

    local exit_code=0 output
    output="$(_pdf_output_store result.pdf out.pdf 2>&1)" || exit_code=$?

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/qpdf.sh" 2>/dev/null || true
    unset -f _qpdf_run

    assert_same "1" "${exit_code}"
    assert_contains "Unable to protect the output file 'out.pdf'" "${output}"
    assert_same "old content" "$(cat out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_output_split()
{
    export PDFMT_PASSWORD="user"
    _pdf_open_inputs write protected.pdf
    _pdf_output_split part_ 4 2

    assert_same "0" "$(protection_of part_1.pdf)"
    assert_same "0" "$(protection_of part_2.pdf)"
    assert_same "4" "$(qpdf --password=user --show-npages part_2.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_makes_the_file_absolute()
{
    echo "user" > password.txt
    PDFMT_OPTIONS["password-file"]="password.txt"

    _pdf_password_prepare_workflow

    assert_same "${PWD}/password.txt" "${PDFMT_OPTIONS[password-file]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_reads_a_pipe_once()
{
    PDFMT_OPTIONS["password-file"]="${TEST_DIR}/pipe"
    mkfifo "${TEST_DIR}/pipe"
    ( echo "user" > "${TEST_DIR}/pipe" ) &

    _pdf_password_prepare_workflow
    wait

    assert_same "user" "${PDFMT_PASSWORD}"
    assert_same "1" "$(_option_is_set password-file; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_bad_file()
{
    PDFMT_OPTIONS["password-file"]="missing.txt"

    local exit_code=0 output
    output="$(_pdf_password_prepare_workflow 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: The password file can not be read: missing.txt" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_asks_once_for_a_protected_argument()
{
    function _pdf_password_can_prompt() { return 0; }
    function _pdf_password_prompt()
    {
        echo x >> "${TEST_DIR}/prompts"
        echo "user"
    }

    _pdf_password_prepare_workflow "some text" plain.pdf restricted.pdf protected.pdf protected.pdf

    assert_same "user" "${PDFMT_PASSWORD}"
    assert_same "1" "$(wc -l < prompts | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_does_not_ask_without_need()
{
    function _pdf_password_can_prompt() { return 0; }
    function _pdf_password_prompt() { echo x >> "${TEST_DIR}/prompts"; echo "user"; }

    _pdf_password_prepare_workflow plain.pdf restricted.pdf out.pdf
    assert_same "" "${PDFMT_PASSWORD:-}"

    export PDFMT_PASSWORD="given"
    _pdf_password_prepare_workflow protected.pdf
    assert_same "given" "${PDFMT_PASSWORD}"

    assert_file_not_exists prompts
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_files_for_qpdf_have_an_extension_that_apparmor_allows()
{
    # On Ubuntu 26.04 qpdf is confined by AppArmor and can only open files that end with .pdf, .qdf or .json. This qpdf
    # records all files that are passed to it with an option or as argument file, so the rule is checked everywhere.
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
    _pdf_open_inputs write protected.pdf
    _pdf_output_begin out.pdf
    _pdf_select_pages "${PDF_FILE}" "${PDF_OUTPUT}" 1-2
    _pdf_output_finish out.pdf
    _pdf_output_split part_ 4 2
    unset -f qpdf

    assert_file_exists out.pdf

    local file
    local -i checked=0
    while IFS= read -r file; do
        checked+=1
        assert_matches '\.(pdf|qdf|json)$' "${file}"
    done < qpdf.files

    assert_greater_than "5" "${checked}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prompt_text()
{
    echo "secret" > terminal
    PDF_TTY="${TEST_DIR}/terminal"

    assert_same "secret" "$(_pdf_password_prompt_text "New password: " 2>/dev/null)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_password_prepare_workflow_new_password_files()
{
    echo "boss" > owner.txt
    mkfifo "${TEST_DIR}/pipe"
    ( echo "client" > "${TEST_DIR}/pipe" ) &

    unset PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
    PDFMT_OPTIONS["owner-password-file"]="owner.txt"
    PDFMT_OPTIONS["user-password-file"]="${TEST_DIR}/pipe"

    _pdf_password_prepare_workflow
    wait

    assert_same "${PWD}/owner.txt" "${PDFMT_OPTIONS[owner-password-file]}"
    assert_same "client" "${PDFMT_USER_PASSWORD}"
    assert_same "1" "$(_option_is_set user-password-file; echo $?)"
    unset PDFMT_USER_PASSWORD
}
