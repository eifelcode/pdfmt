#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/common/pdf.sh"

    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_DIR:-/nonexistent}"
}

# Prints the characters of one page, sorted and without spaces
function page_characters()
{
    pdftotext -f "${2}" -l "${2}" "${1}" - | tr -d '[:space:]' | fold -w 1 | sort | tr -d '\n'
}

# Prints the text of every page (the fixtures contain the page number as text) in one line, e.g. "3 1 5".
function page_texts()
{
    local -r file="${1}"
    local -r num_pages="$(_pdf_get_num_pages "${file}")"

    local texts=""
    for (( i=1; i<=num_pages; i++ )); do
        texts+="$(pdftotext -f "${i}" -l "${i}" "${file}" - | tr -d '[:space:]') "
    done

    echo "${texts% }"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_num_pages()
{
    local exit_code=0
    local result

    result=$(_pdf_get_num_pages "${ROOT_DIR}/tests/_data/pages.pdf") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "8" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_num_pages_file_not_found()
{
    local exit_code=0

    _pdf_get_num_pages "${ROOT_DIR}/tests/_data/unknown-file.pdf" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_single_page()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "5") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "5" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_page_range()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "1-3") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1 2 3" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_multiple_pages()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "1,3,5") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1 3 5" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_multiple_ranges()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "1-3,5-7") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1 2 3 5 6 7" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_mixed_pages_and_ranges()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "1-3,5,8-10") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1 2 3 5 8 9 10" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_max_pages()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "3-5" "5") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "3 4 5" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_page_exceeds_max_pages()
{
    local exit_code=0

    _pdf_parse_ranges "6" "5" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_range_exceeds_max_pages()
{
    local exit_code=0

    _pdf_parse_ranges "3-6" "5" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_invalid_range_order()
{
    local exit_code=0

    _pdf_parse_ranges "3-1" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_invalid_range()
{
    local exit_code=0

    _pdf_parse_ranges "invalid" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_zero_page()
{
    local exit_code=0

    _pdf_parse_ranges "0" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_parse_ranges_with_spaces()
{
    local exit_code=0
    local result

    result=$(_pdf_parse_ranges "1-3, 5, 8-10") || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "1 2 3 5 8 9 10" "${result}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_select_pages()
{
    local exit_code=0
    local -r input="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output="${TEST_DIR}/out.pdf"

    # order and duplicates are kept
    _pdf_select_pages "${input}" "${output}" 3 1 1 5 || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "3 1 1 5" "$(page_texts "${output}")"
    rm -f "${output}"

    # ranges
    _pdf_select_pages "${input}" "${output}" "2-4,8" || exit_code=$?
    assert_same "2 3 4 8" "$(page_texts "${output}")"
    rm -f "${output}"

    # reverse (z is the last page)
    _pdf_select_pages "${input}" "${output}" "z-1" || exit_code=$?
    assert_same "8 7 6 5 4 3 2 1" "$(page_texts "${output}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_select_pages_failure()
{
    local exit_code=0

    _pdf_select_pages "${ROOT_DIR}/tests/_data/pages.pdf" "${TEST_DIR}/out.pdf" 99 >/dev/null 2>&1 || exit_code=$?

    assert_not_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_assemble()
{
    local exit_code=0
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output="${TEST_DIR}/out.pdf"

    # several files and ranges in the given order
    _pdf_assemble "${output}" "${pages}" "1-2" "${pages}" "7-z" "${pages}" "4" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "1 2 7 8 4" "$(page_texts "${output}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_assemble_collate()
{
    local exit_code=0
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output="${TEST_DIR}/out.pdf"

    # interleaved: first of range 1, first of range 2, second of range 1, ...
    _pdf_assemble --collate "${output}" "${pages}" "1-3" "${pages}" "8-6" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "1 8 2 7 3 6" "$(page_texts "${output}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_overlay()
{
    local exit_code=0
    local -r input="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output="${TEST_DIR}/out.pdf"

    # page 1 of the overlay on page 1, page 2 on page 2, ...: duplex-frontside.pdf has the 4 pages "1 3 5 7"
    _pdf_overlay "${input}" "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" "${output}" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "8" "$(_pdf_get_num_pages "${output}")"

    # (the characters of the two texts, sorted, because their order in the extracted text may differ)
    assert_same "1" "$(page_characters "${output}" 1)"
    assert_same "23" "$(page_characters "${output}" 2)"
    assert_same "47" "$(page_characters "${output}" 4)"

    # pages without a counterpart in the overlay stay as they are
    assert_same "5" "$(pdftotext -f 5 -l 5 "${output}" - | tr -d '[:space:]')"
    assert_same "8" "$(pdftotext -f 8 -l 8 "${output}" - | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_split_pages()
{
    local exit_code=0
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"
    local -r output_dir="${TEST_DIR}/split"
    mkdir "${output_dir}"

    # one page per file: 1.pdf ... 8.pdf, no leftovers
    _pdf_split_pages "${pages}" "${output_dir}/" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "1.pdf 2.pdf 3.pdf 4.pdf 5.pdf 6.pdf 7.pdf 8.pdf" "$(cd "${output_dir}" && printf '%s\n' * | tr '\n' ' ' | sed 's/ $//')"
    assert_same "5" "$(pdftotext "${output_dir}/5.pdf" - | tr -d '[:space:]')"
    rm -rf "${output_dir}"

    # three pages per file: 3, 3 and 2 pages; the prefix is part of the name
    mkdir "${output_dir}"
    _pdf_split_pages "${pages}" "${output_dir}/part_" 3 || exit_code=$?
    assert_same "part_1.pdf part_2.pdf part_3.pdf" "$(cd "${output_dir}" && printf '%s\n' * | tr '\n' ' ' | sed 's/ $//')"
    assert_same "1 2 3" "$(page_texts "${output_dir}/part_1.pdf")"
    assert_same "4 5 6" "$(page_texts "${output_dir}/part_2.pdf")"
    assert_same "7 8" "$(page_texts "${output_dir}/part_3.pdf")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_split_pages_failure()
{
    local exit_code=0
    local -r output_dir="${TEST_DIR}/split"
    mkdir "${output_dir}"

    _pdf_split_pages "${TEST_DIR}/unknown-file.pdf" "${output_dir}/" >/dev/null 2>&1 || exit_code=$?

    assert_not_same "0" "${exit_code}"
    assert_same "" "$(ls -A "${output_dir}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_assert_rotation_angle()
{
    local angle exit_code

    for angle in 90 180 270 -90 -180 -270; do
        exit_code=0
        _pdf_assert_rotation_angle "${angle}" || exit_code=$?
        assert_same "0" "${exit_code}" "angle '${angle}'"
    done

    for angle in "" 0 45 360 +90 abc 900; do
        exit_code=0
        _pdf_assert_rotation_angle "${angle}" 2>/dev/null || exit_code=$?
        assert_same "1" "${exit_code}" "angle '${angle}'"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_rotate_pages()
{
    local -r dir="$(mktemp -d)"

    # page 3 is given twice, but rotated once
    _pdf_rotate_pages "${ROOT_DIR}/tests/_data/pages.pdf" "${dir}/out.pdf" 90 3 1 3
    local -r rotations="$(_pdf_get_page_geometry "${dir}/out.pdf" | awk '{ print $5 }' | tr '\n' ' ')"

    rm -rf -- "${dir}"

    assert_same "90 0 90 0 0 0 0 0 " "${rotations}"
}
