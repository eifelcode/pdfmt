#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/sources/command/annotation/show.sh"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_help()
{
    local exit_code=0
    local output

    output="$(command_annotation_show)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_contains "pdfmt annotation show <input file> [type]" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_all_is_the_default()
{
    local -r file="${ROOT_DIR}/tests/_data/annotations.pdf"
    local exit_code=0
    local output

    output="$(command_annotation_show "${file}")" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "$(command_annotation_show "${file}" all)" "${output}"
    assert_same "12" "$(printf '%s\n' "${output}" | grep -c '^Page ')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_author_and_content()
{
    local output
    output="$(command_annotation_show "${ROOT_DIR}/tests/_data/annotations.pdf" text)"

    assert_same 'Page 1: Text, Author: Reviewer, Content: "Sticky note comment"' "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_url_of_a_link()
{
    local type
    for type in link links LINK; do
        assert_same "Page 2: Link, URL: https://www.eifelcode.com" "$(command_annotation_show "${ROOT_DIR}/tests/_data/annotations.pdf" "${type}")" "${type}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_position_without_content()
{
    local output
    output="$(command_annotation_show "${ROOT_DIR}/tests/_data/annotations.pdf" highlight)"

    assert_same "Page 1: Highlight, Rect: [50,715,200,735]" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_every_subtype()
{
    local -A names=(
        [circle]=Circle [freetext]=FreeText [highlight]=Highlight [ink]=Ink [line]=Line [link]=Link
        [square]=Square [squiggly]=Squiggly [stamp]=Stamp [strikeout]=StrikeOut [text]=Text [underline]=Underline
    )

    local type output
    for type in "${!names[@]}"; do
        output="$(command_annotation_show "${ROOT_DIR}/tests/_data/annotations.pdf" "${type}")"

        assert_same "1" "$(printf '%s\n' "${output}" | wc -l | tr -d '[:space:]')" "${type}: one annotation"
        assert_contains ": ${names[${type}]}," "${output}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_aliases_and_lists()
{
    local -r file="${ROOT_DIR}/tests/_data/annotations.pdf"

    assert_same "$(command_annotation_show "${file}" highlight,underline,strikeout,squiggly)" "$(command_annotation_show "${file}" highlights)"
    assert_same "$(command_annotation_show "${file}" text,freetext,popup,ink,square,circle,line,stamp)" "$(command_annotation_show "${file}" comments)"
    assert_same "2" "$(command_annotation_show "${file}" "text, link" | grep -c '^Page ')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_no_matches()
{
    local exit_code=0
    local output

    output="$(command_annotation_show "${ROOT_DIR}/tests/_data/pages.pdf")" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "No matching annotations found." "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_unknown_type()
{
    local exit_code=0
    local output

    output="$(command_annotation_show "${ROOT_DIR}/tests/_data/annotations.pdf" foobar 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: Unknown annotation type or subtype 'foobar'." "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_command_annotation_show_input_file_not_existing()
{
    local exit_code=0
    local output

    output="$(command_annotation_show "${ROOT_DIR}/tests/_data/unknown-file.pdf" 2>/dev/null)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "" "${output}"
}
