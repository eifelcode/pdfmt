#!/usr/bin/env bash
# shellcheck disable=SC2034     # PDFMT_OPTIONS is used by the functions of the sources

# The commands that write an output file: <command>|<arguments>|<the file that exists before>
# Arguments: PAGES (8 pages), FRONT and BACK (4 pages each) are test files, the other names are output files.
COMMANDS=(
    "command_extract_even|PAGES out.pdf|out.pdf"
    "command_extract_odd|PAGES out.pdf|out.pdf"
    "command_extract_range|PAGES 1-3 out.pdf|out.pdf"
    "command_merge_all|FRONT BACK out.pdf|out.pdf"
    "command_merge_duplex|FRONT BACK out.pdf|out.pdf"
    "command_merge_insert|PAGES 2 FRONT out.pdf|out.pdf"
    "command_remove_even|PAGES out.pdf|out.pdf"
    "command_remove_odd|PAGES out.pdf|out.pdf"
    "command_remove_range|PAGES 1-3 out.pdf|out.pdf"
    "command_rotate_all|PAGES 90 out.pdf|out.pdf"
    "command_rotate_even|PAGES 90 out.pdf|out.pdf"
    "command_rotate_odd|PAGES 90 out.pdf|out.pdf"
    "command_rotate_range|PAGES 1-3 90 out.pdf|out.pdf"
    "command_security_remove|PAGES out.pdf|out.pdf"
    "command_security_set|PAGES out.pdf print|out.pdf"
    "command_sort_duplex|PAGES out.pdf|out.pdf"
    "command_sort_move|PAGES 1-2 5 out.pdf|out.pdf"
    "command_sort_random|PAGES out.pdf|out.pdf"
    "command_sort_reverse|PAGES out.pdf|out.pdf"
    "command_sort_swap|PAGES 1 2 out.pdf|out.pdf"
    "command_split_all|PAGES p_|p_1.pdf"
    "command_split_length|PAGES 3 p_|p_1.pdf"
    "command_split_range|PAGES 1-2 3-4 p_|p_1.pdf"
    "command_stamp_text|PAGES Stamp out.pdf|out.pdf"
    "command_annotation_remove|PAGES all out.pdf|out.pdf"
    "command_ocr_add|PAGES out.pdf|out.pdf"
    "command_ocr_remove|PAGES out.pdf|out.pdf"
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
    mkdir -p "${TEST_HOME}/.config/pdfmt"
    cd "${TEST_HOME}" || exit 1

    # config of the commands that need one
    cat > "${HOME}/.config/pdfmt/stamp_text.conf" <<EOF2
stamp.text.font=Helvetica-Bold
stamp.text.font.size=22
stamp.text.font.color="#DC143C"
EOF2

    ASSERTED_FILES=()
    PDFMT_OPTIONS=()

    # the new password of "security set"
    export PDFMT_OWNER_PASSWORD="owner"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    PDFMT_OPTIONS=()
    ASSERTED_FILES=()
    unset PDFMT_OWNER_PASSWORD

    rm -rf -- "${TEST_HOME}"
}

# Replaces the names of the test files in the arguments
function replace_test_files()
{
    local argument
    for argument in "$@"; do
        case "${argument}" in
            PAGES) echo "${ROOT_DIR}/tests/_data/pages.pdf" ;;
            FRONT) echo "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" ;;
            BACK)  echo "${ROOT_DIR}/tests/_data/duplex-backside.pdf" ;;
            *)     echo "${argument}" ;;
        esac
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_commands_overwrite_existing_files_only_with_force()
{
    local entry function_name arguments_text existing_file
    local exit_code output
    local -a arguments

    for entry in "${COMMANDS[@]}"; do
        IFS='|' read -r function_name arguments_text existing_file <<< "${entry}"

        # shellcheck disable=SC2046,SC2086     # the arguments do not contain spaces
        mapfile -t arguments < <(replace_test_files ${arguments_text})

        # the file exists: without --force it is an error and the file stays as it is
        rm -f ./*.pdf
        echo "old content" > "${existing_file}"

        PDFMT_OPTIONS=()
        exit_code=0
        output="$("${function_name}" "${arguments[@]}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${function_name} without --force"
        assert_contains "File already exists: ${existing_file}" "${output}"
        assert_same "old content" "$(cat "${existing_file}")" "${function_name} without --force: file unchanged"

        # with --force it is overwritten
        PDFMT_OPTIONS=()
        PDFMT_OPTIONS["force"]="true"
        exit_code=0
        output="$("${function_name}" "${arguments[@]}" 2>&1)" || exit_code=$?
        assert_same "0" "${exit_code}" "${function_name} with --force: ${output}"
        assert_same "0" "$(qpdf --check "${existing_file}" >/dev/null 2>&1; echo $?)" "${function_name} with --force: valid PDF"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_commands_never_overwrite_their_input_file_with_force()
{
    local exit_code output
    PDFMT_OPTIONS["force"]="true"

    cp "${ROOT_DIR}/tests/_data/pages.pdf" in.pdf
    cp "${ROOT_DIR}/tests/_data/pages.pdf" other.pdf
    local -r checksum="$(cksum < in.pdf)"

    # the input file as output file: single input, several inputs, insert, split (the first output file is the input)
    exit_code=0
    output="$(command_extract_range in.pdf 1-3 in.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "The output file is also an input file" "${output}"

    ASSERTED_FILES=()
    exit_code=0
    output="$(command_merge_all other.pdf in.pdf in.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "The output file is also an input file" "${output}"

    ASSERTED_FILES=()
    exit_code=0
    output="$(command_merge_insert in.pdf 2 other.pdf in.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"

    ASSERTED_FILES=()
    cp in.pdf p_1.pdf
    exit_code=0
    output="$(command_split_all p_1.pdf p_ 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "The output file is also an input file" "${output}"

    # the input files are untouched
    assert_same "${checksum}" "$(cksum < in.pdf)"
    assert_same "${checksum}" "$(cksum < p_1.pdf)"
}
