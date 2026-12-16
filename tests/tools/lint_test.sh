#!/usr/bin/env bash

# Tests of "make lint", in a copy of the Makefile with a minimal project

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    PROJECT_DIR="$(mktemp -d)"
    cp "${ROOT_DIR}/Makefile" "${ROOT_DIR}/VERSION" "${PROJECT_DIR}/"

    mkdir "${PROJECT_DIR}/sources" "${PROJECT_DIR}/tests" "${PROJECT_DIR}/completions"
    write_valid_script "sources/valid.sh"
    write_valid_script "tests/valid.sh"
    write_valid_script "completions/valid.bash"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${PROJECT_DIR}"
}

function write_valid_script()
{
    printf '#!/usr/bin/env bash\necho "valid"\n' > "${PROJECT_DIR}/$1"
}

# A script with a finding of shellcheck (SC2086: unquoted variable)
function write_invalid_script()
{
    # shellcheck disable=SC2016     # the variables belong to the written script
    printf '#!/usr/bin/env bash\nvalue="a b"\necho $value\n' > "${PROJECT_DIR}/$1"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_lint_succeeds_without_findings()
{
    local exit_code=0 output
    output="$(make -C "${PROJECT_DIR}" lint 2>&1)" || exit_code=$?

    assert_same "0" "${exit_code}" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_lint_fails_with_a_finding()
{
    local file exit_code output

    # in each of the checked directories; the file is not the last one that is checked
    for file in sources/a-invalid.sh tests/a-invalid.sh completions/a-invalid.bash; do
        write_invalid_script "${file}"

        exit_code=0
        output="$(make -C "${PROJECT_DIR}" lint 2>&1)" || exit_code=$?

        assert_not_same "0" "${exit_code}" "${file}"
        assert_contains "SC2086" "${output}"

        rm -- "${PROJECT_DIR}/${file}"
    done
}
