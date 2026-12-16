#!/usr/bin/env bash

# Prints what the bash completion offers for the given words, sorted (the last word is the one that is completed)
function completions_for()
{
    (
        # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
        source "${ROOT_DIR}/completions/pdfmt.bash"

        COMP_WORDS=(pdfmt "$@")
        COMP_CWORD=$#
        COMPREPLY=()
        _pdfmt_completions

        printf '%s\n' "${COMPREPLY[@]}" | LC_ALL=C sort
    )
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_completion_offers_every_command()
{
    local expected
    expected="$( {
        local directory
        for directory in "${ROOT_DIR}"/sources/command/*/; do
            basename "${directory}"
        done
        echo help
        echo version
    } | LC_ALL=C sort )"

    assert_same "${expected}" "$(completions_for "")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_completion_offers_exactly_the_existing_subcommands()
{
    local directory file command expected

    for directory in "${ROOT_DIR}"/sources/command/*/; do
        command="$(basename "${directory}")"

        # every file of a command is a subcommand, except the ones that start with an underscore
        expected="$(
            for file in "${directory}"*.sh; do
                file="$(basename "${file}" .sh)"
                [[ "${file}" == _* ]] || echo "${file}"
            done | LC_ALL=C sort
        )"

        assert_same "${expected}" "$(completions_for "${command}" "")" "subcommands of '${command}'"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_completion_offers_pdf_files_and_directories()
{
    local -r directory="$(mktemp -d)"
    mkdir "${directory}/scans"
    touch "${directory}/scan.pdf" "${directory}/scan.PDF2" "${directory}/scanned.PDF" "${directory}/scan.txt"

    local -r output="$(cd "${directory}" && completions_for split all "sca")"
    local -r nested="$(cd "${directory}" && touch scans/a.pdf && completions_for split all "scans/")"
    rm -rf -- "${directory}"

    assert_same $'scan.pdf\nscanned.PDF\nscans' "${output}"
    assert_same "scans/a.pdf" "${nested}"
}
