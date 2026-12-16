#!/usr/bin/env bash

# Smoke test of the built program (dist/pdfmt): it is the one file that is released, and no other test runs it. The
# tests of the single sources can pass, although the build misses a file or the commands are not connected correctly.
# "make test" builds the program first.

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export DIST="${ROOT_DIR}/dist/pdfmt"

    if [[ ! -x "${DIST}" ]]; then
        fail "${DIST} does not exist, run make build first"
    fi

    export TEST_DIR="/tmp/bashunit_dist_test_$$"
    export HOME="${TEST_DIR}"
    mkdir -p "${TEST_DIR}"
    cd "${TEST_DIR}" || exit 1
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_DIR}"
}

# Prints the text of every page of a PDF in one line, e.g. "1 2 3"
function page_texts()
{
    local -r file="${1}"
    local texts=""
    local page
    for (( page=1; page<=$(qpdf --show-npages "${file}"); page++ )); do
        texts+="$(pdftotext -f "${page}" -l "${page}" "${file}" - | tr -d '[:space:]') "
    done
    echo "${texts% }"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_is_a_valid_script()
{
    assert_same "#!/usr/bin/env bash" "$(head -n 1 "${DIST}")"
    assert_same "0" "$(bash -n "${DIST}" >/dev/null 2>&1; echo $?)"

    # it does not source anything: everything is in the file
    assert_same "0" "$(grep -c '^source \|^\. ' "${DIST}" || true)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_has_every_function_of_the_sources()
{
    local function_name
    local missing=""

    while read -r function_name; do
        if ! grep -q "^function ${function_name}()" "${DIST}"; then
            missing+="${function_name} "
        fi
    done < <(grep -h -o -E '^function [A-Za-z_][A-Za-z0-9_]*' "${ROOT_DIR}"/sources/main.sh "${ROOT_DIR}"/sources/common/*.sh "${ROOT_DIR}"/sources/command/*.sh "${ROOT_DIR}"/sources/command/*/*.sh | sed 's/^function //')

    assert_same "" "${missing}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_version()
{
    local -r version="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"

    assert_same "${version}" "$("${DIST}" version)"
    assert_same "${version}" "$("${DIST}" --version)"
    assert_same "${version}" "$("${DIST}" -v)"
    assert_contains "v${version}" "$("${DIST}" help)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_help_and_errors()
{
    local exit_code=0
    local output

    output="$("${DIST}")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_contains "pdfmt - PDF Multi-Tool" "${output}"
    assert_same "${output}" "$("${DIST}" help)"
    assert_same "${output}" "$("${DIST}" --help)"

    exit_code=0
    output="$("${DIST}" foobar 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: Unknown command 'foobar'" "${output}"

    exit_code=0
    output="$("${DIST}" version --unknown-option 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Unknown option '--unknown-option'" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_every_command_is_reachable()
{
    local group
    local command
    local file
    local exit_code
    local output

    for file in "${ROOT_DIR}"/sources/command/*/*.sh; do
        command="$(basename "${file}" .sh)"
        group="$(basename "$(dirname "${file}")")"

        # (internal files of the groups)
        [[ "${command}" == _* || "${command}" == "help" ]] && continue

        # the help of the command: without arguments it shows what the command does
        exit_code=0
        output="$("${DIST}" "${group}" "${command}" 2>&1)" || exit_code=$?
        assert_same "0" "${exit_code}" "pdfmt ${group} ${command}"
        assert_not_same "" "${output}" "pdfmt ${group} ${command}: output"
    done

    # the help of every group lists its commands
    for file in "${ROOT_DIR}"/sources/command/*/_index.sh; do
        group="$(basename "$(dirname "${file}")")"

        exit_code=0
        output="$("${DIST}" "${group}" help 2>&1)" || exit_code=$?
        assert_same "0" "${exit_code}" "pdfmt ${group} help"
        assert_contains "pdfmt ${group} <command>" "${output}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_works_with_pdf_files()
{
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"

    # extract, merge, reverse, split
    "${DIST}" extract range "${pages}" 2-3 extract.pdf
    assert_same "2 3" "$(page_texts extract.pdf)"

    "${DIST}" merge all extract.pdf "${pages}" merged.pdf
    assert_same "10" "$(qpdf --show-npages merged.pdf)"

    "${DIST}" sort reverse extract.pdf reverse.pdf
    assert_same "3 2" "$(page_texts reverse.pdf)"

    mkdir parts
    "${DIST}" split all "${pages}" parts/page_ >/dev/null
    assert_same "8" "$(find parts -name 'page_*.pdf' | wc -l | tr -d ' ')"
    assert_same "5" "$(pdftotext parts/page_5.pdf - | tr -d '[:space:]')"

    # the stamp is real text
    "${DIST}" stamp text extract.pdf "Paid" stamped.pdf
    assert_contains "Paid" "$(pdftotext stamped.pdf -)"
    assert_same "2" "$(qpdf --show-npages stamped.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_options()
{
    local exit_code=0
    local output
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"

    # an existing file is only overwritten with --force (before or after the command)
    "${DIST}" extract range "${pages}" 1 out.pdf
    output="$("${DIST}" extract range "${pages}" 2 out.pdf 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "File already exists: out.pdf" "${output}"
    assert_same "1" "$(page_texts out.pdf)"

    "${DIST}" extract range "${pages}" 2 out.pdf --force
    assert_same "2" "$(page_texts out.pdf)"
    "${DIST}" --force extract range "${pages}" 3 out.pdf
    assert_same "3" "$(page_texts out.pdf)"

    # an input file is never overwritten
    exit_code=0
    output="$("${DIST}" extract range out.pdf 1 out.pdf --force 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "The output file is also an input file" "${output}"

    # settings of the config files can be overridden for one call, options are in the help of the commands
    "${DIST}" stamp text out.pdf "Top" top.pdf --stamp.text.position=topleft
    "${DIST}" stamp text out.pdf "Bottom" bottom.pdf --stamp.text.position=bottomleft
    assert_contains "Top" "$(pdftotext top.pdf -)"
    assert_contains "Bottom" "$(pdftotext bottom.pdf -)"

    # the option changes where the stamp is: the pages look different
    pdftoppm -f 1 -singlefile -png top.pdf top
    pdftoppm -f 1 -singlefile -png bottom.pdf bottom
    assert_not_same "0" "$(compare -metric AE top.png bottom.png null: 2>&1 || true)"
    assert_contains "--stamp.text.position=<value>" "$("${DIST}" stamp text)"
    assert_contains "--force" "$("${DIST}" extract range)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_workflow_with_a_protected_file()
{
    # the real program: a workflow with several pdfmt calls, in another directory than the password file
    local -r dir="$(mktemp -d)"
    mkdir -p "${dir}/home/.config/pdfmt" "${dir}/bin" "${dir}/workflows" "${dir}/elsewhere"
    ln -s "${ROOT_DIR}/dist/pdfmt" "${dir}/bin/pdfmt"
    printf 'workflow.paths=%s\n' "${dir}/workflows" > "${dir}/home/.config/pdfmt/workflow.conf"

    cat > "${dir}/workflows/steps" <<EOF2
#!/usr/bin/env bash
# Three steps
set -e
input="\$PWD/\$1"
output="\$PWD/\$2"
cd "${dir}/elsewhere"
pdfmt extract range "\$input" 1-4 step1.pdf
pdfmt rotate all step1.pdf 90 step2.pdf
pdfmt sort reverse step2.pdf "\$output"
EOF2
    chmod +x "${dir}/workflows/steps"

    qpdf --encrypt user owner 256 -- "${ROOT_DIR}/tests/_data/pages.pdf" "${dir}/in.pdf"
    echo "user" > "${dir}/password.txt"

    local exit_code=0 output
    output="$(
        cd "${dir}" || exit 1
        unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE
        HOME="${dir}/home" PATH="${dir}/bin:${PATH}" pdfmt workflow run steps in.pdf out.pdf --password-file=password.txt 2>&1
    )" || exit_code=$?

    local -r pages="$(qpdf --password=user --show-npages "${dir}/out.pdf" 2>&1)"
    local protection=0
    qpdf --requires-password "${dir}/out.pdf" || protection=$?
    local -r intermediate="$(qpdf --requires-password "${dir}/elsewhere/step1.pdf"; echo $?)"

    rm -rf -- "${dir}"

    assert_same "0" "${exit_code}" "${output}"
    assert_same "4" "${pages}"
    assert_same "0" "${protection}" "the result needs the password"
    assert_same "0" "${intermediate}" "the intermediate files need the password"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_dist_workflow_that_sets_the_security()
{
    # the password files are given relative to the call, the workflow works in another directory
    local -r dir="$(mktemp -d)"
    mkdir -p "${dir}/home/.config/pdfmt" "${dir}/bin" "${dir}/workflows" "${dir}/elsewhere"
    ln -s "${ROOT_DIR}/dist/pdfmt" "${dir}/bin/pdfmt"
    printf 'workflow.paths=%s\n' "${dir}/workflows" > "${dir}/home/.config/pdfmt/workflow.conf"

    cat > "${dir}/workflows/lock" <<EOF2
#!/usr/bin/env bash
# Extract and protect
set -e
input="\$PWD/\$1"
output="\$PWD/\$2"
cd "${dir}/elsewhere"
pdfmt extract range "\$input" 1-3 part.pdf
pdfmt security set part.pdf "\$output" print
EOF2
    chmod +x "${dir}/workflows/lock"

    cp "${ROOT_DIR}/tests/_data/pages.pdf" "${dir}/in.pdf"
    echo "boss" > "${dir}/owner.txt"
    echo "client" > "${dir}/user.txt"

    local exit_code=0 output
    output="$(
        cd "${dir}" || exit 1
        unset PDFMT_PASSWORD PDFMT_PASSWORD_FILE PDFMT_OWNER_PASSWORD PDFMT_USER_PASSWORD
        HOME="${dir}/home" PATH="${dir}/bin:${PATH}" pdfmt workflow run lock in.pdf out.pdf --owner-password-file=owner.txt --user-password-file=user.txt 2>&1
    )" || exit_code=$?

    local -r encryption="$(qpdf --password=client --show-encryption "${dir}/out.pdf" 2>&1)"

    rm -rf -- "${dir}"

    assert_same "0" "${exit_code}" "${output}"
    assert_contains "Supplied password is user password" "${encryption}"
    assert_contains "extract for any purpose: not allowed" "${encryption}"
}
