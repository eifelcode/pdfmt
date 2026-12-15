#!/usr/bin/env bash
# shellcheck disable=SC2034     # ASSERTED_FILES and PDFMT_OPTIONS are used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR" || exit 1

    ASSERTED_FILES=()
    PDFMT_OPTIONS=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "$TEST_DIR"

    ASSERTED_FILES=()
    PDFMT_OPTIONS=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_installed()
{
    local exit_code=0

    _assert_is_installed cat || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_is_installed foobarbazbubu || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_file()
{
    local exit_code=0

    _assert_is_file "${ROOT_DIR}/tests/_data/pages.pdf" || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_is_file "${ROOT_DIR}/tests/_data/unknown-file" || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_not_file()
{
    local exit_code=0

    _assert_is_not_file "${ROOT_DIR}/tests/_data/unknown-file" || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_is_not_file "${ROOT_DIR}/tests/_data/pages.pdf" || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_not_empty()
{
    local exit_code=0

    _assert_is_not_empty "foobar" || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_is_not_empty "" || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_digit()
{
    local exit_code=0

    _assert_is_digit "123456789" || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_is_digit "123abc" || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_matches_regex()
{
    local exit_code=0

    _assert_matches_regex '^[^/]+$' "foobar" || exit_code=$?
    assert_same "0" "${exit_code}"

    _assert_matches_regex '^[^/]+$' "foo/bar" || exit_code=$?
    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_not_file_with_force()
{
    local exit_code=0
    local output
    echo "old" > existing.txt

    # without --force an existing file is an error ...
    output="$(_assert_is_not_file existing.txt 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: File already exists: existing.txt" "${output}"

    # ... with --force it is accepted (it is overwritten), a missing file is fine anyway
    PDFMT_OPTIONS["force"]="true"
    exit_code=0
    _assert_is_not_file existing.txt || exit_code=$?
    assert_same "0" "${exit_code}"

    exit_code=0
    _assert_is_not_file missing.txt || exit_code=$?
    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_not_file_with_force_never_overwrites_an_input_file()
{
    local exit_code
    local output
    echo "input" > input.txt
    echo "other" > other.txt
    mkdir sub
    ln input.txt hardlink.txt
    ln -s input.txt symlink.txt

    PDFMT_OPTIONS["force"]="true"
    _assert_is_file input.txt

    # the input file itself, also under another name (path, hard link, symbolic link)
    for output_file in input.txt ./input.txt sub/../input.txt "${TEST_DIR}/input.txt" hardlink.txt symlink.txt; do
        exit_code=0
        output="$(_assert_is_not_file "${output_file}" 2>&1)" || exit_code=$?
        assert_same "1" "${exit_code}" "${output_file}"
        assert_same "ERROR: The output file is also an input file, it can not be overwritten: ${output_file}" "${output}"
    done

    # another existing file may be overwritten
    exit_code=0
    _assert_is_not_file other.txt || exit_code=$?
    assert_same "0" "${exit_code}"

    # the content of the input file is still there
    assert_same "input" "$(cat input.txt)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_common_assert_is_file_remembers_the_files()
{
    local exit_code=0
    echo "a" > a.txt
    echo "b" > b.txt

    _assert_is_file a.txt
    _assert_is_file b.txt
    _assert_is_file missing.txt >/dev/null 2>&1 || exit_code=$?

    # only existing files are remembered
    assert_same "1" "${exit_code}"
    assert_same "a.txt b.txt" "${ASSERTED_FILES[*]}"
}

