#!/usr/bin/env bash
# shellcheck disable=SC2034,SC2329     # the globals are used by the sources, the functions replace functions of the sources

# All commands with password protected input files.
#
# The commands that create PDF files: <command>|<arguments>|<the files that are created>
# IN is a protected file with 8 pages (user password "user", printing not allowed), the other names are output files.
WRITING_COMMANDS=(
    "command_annotation_remove|IN all out.pdf|out.pdf"
    "command_extract_even|IN out.pdf|out.pdf"
    "command_extract_odd|IN out.pdf|out.pdf"
    "command_extract_range|IN 1-3 out.pdf|out.pdf"
    "command_merge_all|IN IN out.pdf|out.pdf"
    "command_merge_duplex|IN IN out.pdf|out.pdf"
    "command_merge_insert|IN 2 IN out.pdf|out.pdf"
    "command_ocr_add|IN out.pdf|out.pdf"
    "command_ocr_remove|IN out.pdf|out.pdf"
    "command_remove_even|IN out.pdf|out.pdf"
    "command_remove_odd|IN out.pdf|out.pdf"
    "command_remove_range|IN 1-3 out.pdf|out.pdf"
    "command_rotate_all|IN 90 out.pdf|out.pdf"
    "command_rotate_even|IN 90 out.pdf|out.pdf"
    "command_rotate_odd|IN 90 out.pdf|out.pdf"
    "command_rotate_range|IN 1-3 90 out.pdf|out.pdf"
    "command_sort_duplex|IN out.pdf|out.pdf"
    "command_sort_move|IN 1-2 5 out.pdf|out.pdf"
    "command_sort_random|IN out.pdf|out.pdf"
    "command_sort_reverse|IN out.pdf|out.pdf"
    "command_sort_swap|IN 1 2 out.pdf|out.pdf"
    "command_split_all|IN p_|p_1.pdf p_2.pdf p_3.pdf p_4.pdf p_5.pdf p_6.pdf p_7.pdf p_8.pdf"
    "command_split_length|IN 3 p_|p_1.pdf p_2.pdf p_3.pdf"
    "command_split_range|IN 1-2 3-4 p_|p_1.pdf p_2.pdf"
    "command_stamp_text|IN Stamp out.pdf|out.pdf"
)

# The commands that only read
READING_COMMANDS=(
    command_annotation_list
    command_annotation_show
    command_ocr_exists
    command_ocr_show
)

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    local file
    for file in "${ROOT_DIR}"/sources/command/*/*.sh; do
        # shellcheck disable=SC1090
        source "${file}"
    done

    export TEST_HOME="/tmp/bashunit_test_$$"
    export HOME="${TEST_HOME}"
    mkdir -p "${TEST_HOME}/.config/pdfmt" "${TEST_HOME}/bin"
    cd "${TEST_HOME}" || exit 1

    printf 'ocr.language=eng\nocr.plugin=\n' > "${HOME}/.config/pdfmt/ocr.conf"
    cat > "${HOME}/.config/pdfmt/stamp_text.conf" <<CONF
stamp.text.font=Helvetica-Bold
stamp.text.font.size=22
stamp.text.font.color="#DC143C"
CONF

    qpdf --encrypt user owner 256 --print=none -- "${ROOT_DIR}/tests/_data/pages.pdf" protected.pdf

    unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE
    export PDFMT_PASSWORD="user"
    PDFMT_OPTIONS=()
    ASSERTED_FILES=()
    PDF_PASSWORD=""

    function _pdf_password_can_prompt() { return 1; }
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    unset PDFMT_PASSWORD
    PDFMT_OPTIONS=()
    ASSERTED_FILES=()

    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "${ROOT_DIR}/sources/common/pdf_protection.sh"
    rm -rf -- "${TEST_HOME}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_every_created_file_is_protected_like_the_input_file()
{
    local entry function_name arguments_text created_text created
    local exit_code output encryption
    local -a arguments

    for entry in "${WRITING_COMMANDS[@]}"; do
        IFS='|' read -r function_name arguments_text created_text <<< "${entry}"
        read -ra arguments <<< "${arguments_text//IN/protected.pdf}"
        rm -f out.pdf p_*.pdf

        exit_code=0
        output="$("${function_name}" "${arguments[@]}" 2>&1)" || exit_code=$?
        assert_same "0" "${exit_code}" "${function_name}: ${output}"

        for created in ${created_text}; do
            # a password is needed ...
            exit_code=0
            qpdf --requires-password "${created}" || exit_code=$?
            assert_same "0" "${exit_code}" "${function_name}: ${created} needs a password"

            # ... it is the same one, and printing is still not allowed
            encryption="$(qpdf --password=user --show-encryption "${created}" 2>&1)" || true
            assert_contains "Supplied password is user password" "${encryption}"
            assert_contains "print low resolution: not allowed" "${encryption}"
        done
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_nothing_is_created_without_the_password()
{
    unset PDFMT_PASSWORD

    local entry function_name arguments_text created_text created
    local exit_code output
    local -a arguments

    for entry in "${WRITING_COMMANDS[@]}"; do
        IFS='|' read -r function_name arguments_text created_text <<< "${entry}"
        read -ra arguments <<< "${arguments_text//IN/protected.pdf}"
        rm -f out.pdf p_*.pdf

        exit_code=0
        output="$("${function_name}" "${arguments[@]}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${function_name}"
        assert_contains "is protected with a password" "${output}"

        for created in ${created_text}; do
            assert_file_not_exists "${created}"
        done
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_the_content_is_right()
{
    command_extract_range protected.pdf 2-4 out.pdf
    qpdf --password=user --decrypt out.pdf plain.pdf

    assert_same "234" "$(pdftotext plain.pdf - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_ocr_of_a_protected_scan()
{
    qpdf --encrypt user owner 256 -- "${ROOT_DIR}/tests/_data/no-ocr.pdf" scan.pdf

    command_ocr_add scan.pdf out.pdf
    qpdf --password=user --decrypt out.pdf plain.pdf

    assert_same "PDFwithnoOCR" "$(pdftotext plain.pdf - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_reading_commands()
{
    qpdf --encrypt user owner 256 -- "${ROOT_DIR}/tests/_data/annotations.pdf" annotations.pdf

    assert_contains "Highlight" "$(command_annotation_list annotations.pdf)"
    assert_contains "https://www.eifelcode.com" "$(command_annotation_show annotations.pdf links)"
    assert_same "true" "$(command_ocr_exists protected.pdf)"
    assert_contains "8" "$(command_ocr_show protected.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_reading_commands_without_the_password()
{
    unset PDFMT_PASSWORD

    local function_name exit_code output expected
    for function_name in "${READING_COMMANDS[@]}"; do
        # exit code 1 of "ocr exists" means "no text"
        expected=1
        [[ "${function_name}" == command_ocr_exists ]] && expected=2

        exit_code=0
        output="$("${function_name}" protected.pdf 2>&1)" || exit_code=$?
        assert_same "${expected}" "${exit_code}" "${function_name}"
        assert_contains "is protected with a password" "${output}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_password_file_option()
{
    unset PDFMT_PASSWORD
    echo "user" > password.txt
    PDFMT_OPTIONS["password-file"]="password.txt"

    local exit_code=0
    command_sort_reverse protected.pdf out.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_restrictions_without_a_password_are_kept()
{
    unset PDFMT_PASSWORD
    qpdf --encrypt "" owner 256 --print=none -- "${ROOT_DIR}/tests/_data/pages.pdf" restricted.pdf

    command_extract_range restricted.pdf 1-3 out.pdf

    assert_contains "print low resolution: not allowed" "$(qpdf --show-encryption out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_merge_of_a_plain_and_a_protected_file()
{
    command_merge_all "${ROOT_DIR}/tests/_data/pages.pdf" protected.pdf out.pdf

    assert_contains "Supplied password is user password" "$(qpdf --password=user --show-encryption out.pdf)"
    assert_same "16" "$(qpdf --password=user --show-npages out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_merge_of_differently_protected_files()
{
    qpdf --encrypt user owner 256 -- "${ROOT_DIR}/tests/_data/pages.pdf" other.pdf

    local exit_code=0 output
    output="$(command_merge_all protected.pdf other.pdf out.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "are protected differently" "${output}"
    assert_file_not_exists out.pdf
}
