#!/usr/bin/env bash

# The script runs on Linux (GNU tools) and on macOS (BSD tools), the CI tests both.

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}/sources" "${TEST_DIR}/tests" "${TEST_DIR}/tools"
    cd "${TEST_DIR}" || exit 1
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_DIR}"
}

# Runs the formatting script in the test directory
function format()
{
    bash "${ROOT_DIR}/tools/format-code.sh"
}

# Asserts that the content of a file is exactly the given text (printf format, so "\n" and "\t" can be used)
function assert_file_content()
{
    local -r file="${1}"
    local -r expected="${2}"
    local -r label="${3:-${file}}"

    # (od shows every byte, so spaces and line breaks are compared exactly)
    assert_same "$(printf '%b' "${expected}" | od -c)" "$(od -c < "${file}")" "${label}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_replaces_tabs_and_removes_trailing_whitespace()
{
    printf '#!/usr/bin/env bash\nfunction a()\n{\n\techo "x"\t\n\t\techo "y"   \n}\n' > sources/a.sh

    local output
    output="$(format)"

    assert_file_content sources/a.sh '#!/usr/bin/env bash\nfunction a()\n{\n    echo "x"\n        echo "y"\n}\n'
    assert_contains "Formatted: sources/a.sh" "${output}"
    assert_contains "1 file(s) formatted" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_newline_and_empty_lines_at_the_end_of_the_file()
{
    # no newline at the end
    printf 'echo "a"' > sources/no_newline.sh
    # empty lines (also with spaces and tabs) at the end
    printf 'echo "b"\n\n\n   \n\t\n' > sources/empty_lines.sh
    # one empty line at the end (the kind of mistake that appending text to a file makes)
    printf 'function b()\n{\n    :\n}\n\n' > tests/one_empty_line.sh
    # empty lines in the middle stay
    printf 'echo "c"\n\n\necho "d"\n' > tools/middle.sh

    format >/dev/null

    assert_file_content sources/no_newline.sh 'echo "a"\n'
    assert_file_content sources/empty_lines.sh 'echo "b"\n'
    assert_file_content tests/one_empty_line.sh 'function b()\n{\n    :\n}\n'
    assert_file_content tools/middle.sh 'echo "c"\n\n\necho "d"\n'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_normalizes_the_shebang()
{
    printf '#!/bin/bash\necho "a"\n' > sources/bin_bash.sh
    printf '#!/usr/local/bin/bash -e\necho "b"\n' > sources/local_bash.sh
    printf '#!/usr/bin/env bash\necho "c"\n' > sources/env_bash.sh
    # only the first line is a shebang; later "#!" lines are comments and stay
    printf 'echo "d"\n#!/bin/sh\n' > sources/not_first.sh

    format >/dev/null

    assert_file_content sources/bin_bash.sh '#!/usr/bin/env bash\necho "a"\n'
    assert_file_content sources/local_bash.sh '#!/usr/bin/env bash\necho "b"\n'
    assert_file_content sources/env_bash.sh '#!/usr/bin/env bash\necho "c"\n'
    assert_file_content sources/not_first.sh 'echo "d"\n#!/bin/sh\n'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_adds_a_space_after_the_comment_character()
{
    printf '#comment\n    #indented\n\t#with tab\necho "x" #not at the start\n' > sources/comments.sh
    # unchanged: shebang, "##", "#!", an empty comment, comments that have a space already
    printf '#!/usr/bin/env bash\n##double\n#!bang\n#\n# space\n    #\n    ## double\n' > sources/unchanged.sh

    format >/dev/null

    assert_file_content sources/comments.sh '# comment\n    # indented\n    # with tab\necho "x" #not at the start\n'
    assert_file_content sources/unchanged.sh '#!/usr/bin/env bash\n##double\n#!bang\n#\n# space\n    #\n    ## double\n'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_keeps_utf8_characters()
{
    printf 'echo "Grüße 5€ \xe2\x9c\x93"\t\n' > tests/utf8.sh

    LC_ALL=en_US.UTF-8 format >/dev/null

    assert_file_content tests/utf8.sh 'echo "Gr\xc3\xbc\xc3\x9fe 5\xe2\x82\xac \xe2\x9c\x93"\n'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_changes_only_shell_scripts_of_the_directories()
{
    printf '\techo "x"   \n\n\n' > sources/script.sh
    printf '\ttext   \n\n\n' > sources/text.txt
    printf '\techo "x"   \n\n\n' > sources/script.bash
    mkdir -p other
    printf '\techo "x"   \n\n\n' > other/script.sh
    printf '\techo "x"   \n\n\n' > sources/deeper.sh
    mkdir -p sources/sub/dir
    printf '\techo "deep"   \n\n\n' > sources/sub/dir/deep.sh

    format >/dev/null

    # scripts in the directories (also in sub directories) are formatted ...
    assert_file_content sources/script.sh '    echo "x"\n'
    assert_file_content sources/sub/dir/deep.sh '    echo "deep"\n'

    # ... other files and other directories are not
    assert_file_content sources/text.txt '\ttext   \n\n\n'
    assert_file_content sources/script.bash '\techo "x"   \n\n\n'
    assert_file_content other/script.sh '\techo "x"   \n\n\n'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_changes_nothing_that_is_formatted_and_leaves_no_files()
{
    printf '#!/usr/bin/env bash\n\n# comment\nfunction a()\n{\n    echo "x"\n}\n' > sources/clean.sh
    printf '\techo "dirty"  \n' > sources/dirty.sh

    local output
    output="$(format)"
    assert_contains "Formatted: sources/dirty.sh" "${output}"
    assert_not_contains "Formatted: sources/clean.sh" "${output}"

    # the second run has nothing to do (and does not touch the files)
    output="$(format)"
    assert_same "0 file(s) formatted" "${output}"

    # no backup files of "sed -i" (e.g. "*-e" on macOS)
    assert_same "" "$(find . -type f \( -name '*-e' -o -name '*.bak' -o -name '*.orig' \) | tr '\n' ' ')"
    assert_same "./sources/clean.sh ./sources/dirty.sh" "$(find ./sources -type f | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_keeps_the_mode_of_the_files()
{
    printf '\techo "x"\n' > tools/tool.sh
    chmod 755 tools/tool.sh

    format >/dev/null

    assert_file_content tools/tool.sh '    echo "x"\n'
    assert_same "1" "$([[ -x tools/tool.sh ]] && echo 1 || echo 0)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_without_the_directories()
{
    local exit_code=0
    local output
    mkdir -p "${TEST_DIR}/empty"
    cd "${TEST_DIR}/empty" || exit 1

    output="$(format)" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "0 file(s) formatted" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_format_code_the_project_is_formatted()
{
    # sources, tests and tools of the project are formatted: the script does not change a file (a copy is formatted)
    local -r copy="${TEST_DIR}/project"
    mkdir -p "${copy}"
    cp -R "${ROOT_DIR}/sources" "${ROOT_DIR}/tools" "${copy}/"
    mkdir -p "${copy}/tests"
    local file
    while IFS= read -r file; do
        mkdir -p "${copy}/tests/$(dirname "${file}")"
        cp "${ROOT_DIR}/tests/${file}" "${copy}/tests/${file}"
    done < <(cd "${ROOT_DIR}/tests" && find . -type f -name '*.sh')

    cd "${copy}" || exit 1
    local output
    output="$(format)"

    assert_same "0 file(s) formatted" "${output}"
}
