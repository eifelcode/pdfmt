#!/usr/bin/env bash
# shellcheck disable=SC2034     # OPTION_FLAGS is used by options.sh

# the switches of pdfmt (set_up replaces them by switches for the tests)
REAL_OPTION_FLAGS=("${OPTION_FLAGS[@]}")

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    PDFMT_OPTIONS=()
    PDFMT_ARGS=()

    # switches are only registered when a command implements them; the tests need some
    OPTION_FLAGS=(force dry-run)

    # no options in the environment of the tests
    local variable
    for variable in $(compgen -v PDFMT_ | grep -v -E '^PDFMT_(OPTIONS|ARGS)$' || true); do
        unset "${variable}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    OPTION_FLAGS=()
    PDFMT_OPTIONS=()
    PDFMT_ARGS=()

    local variable
    for variable in $(compgen -v PDFMT_ | grep -v -E '^PDFMT_(OPTIONS|ARGS)$' || true); do
        unset "${variable}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_without_options()
{
    local exit_code=0

    _options_parse scan adf "out put.pdf" || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "3" "${#PDFMT_ARGS[@]}"
    assert_same "scan|adf|out put.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "0" "${#PDFMT_OPTIONS[@]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_config_override_anywhere()
{
    local exit_code=0

    # before the command
    _options_parse --scan.paper.format=A3 scan adf out.pdf || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "scan|adf|out.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "A3" "${PDFMT_OPTIONS[scan.paper.format]}"

    # after the command
    _options_parse scan adf out.pdf --scan.paper.format=A5 || exit_code=$?
    assert_same "scan|adf|out.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "A5" "${PDFMT_OPTIONS[scan.paper.format]}"

    # in between, several options; the options of an earlier call are gone
    _options_parse scan --scan.mode=Gray adf --scan.resolution=600 out.pdf || exit_code=$?
    assert_same "scan|adf|out.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "Gray 600 2" "${PDFMT_OPTIONS[scan.mode]} ${PDFMT_OPTIONS[scan.resolution]} ${#PDFMT_OPTIONS[@]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_values()
{
    # the value can contain spaces, "=" and can be empty; the last one wins
    _options_parse --stamp.text.font.color="#DC143C" --workflow.paths="/a b:/c=d" --scan.device= --scan.mode=Gray --scan.mode=Color

    assert_same "#DC143C" "${PDFMT_OPTIONS[stamp.text.font.color]}"
    assert_same "/a b:/c=d" "${PDFMT_OPTIONS[workflow.paths]}"
    assert_same "" "${PDFMT_OPTIONS[scan.device]}"
    assert_same "Color" "${PDFMT_OPTIONS[scan.mode]}"
    assert_same "0" "${#PDFMT_ARGS[@]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_switches()
{
    local exit_code=0
    local output

    _options_parse merge all a.pdf b.pdf --force out.pdf --dry-run || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "merge|all|a.pdf|b.pdf|out.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "true true" "${PDFMT_OPTIONS[force]} ${PDFMT_OPTIONS[dry-run]}"

    # a switch has no value
    exit_code=0
    output="$(_options_parse --force=yes 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The option '--force' does not take a value" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_setting_needs_a_value()
{
    local exit_code=0
    local output

    output="$(_options_parse scan adf out.pdf --scan.paper.format 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_same "ERROR: The option '--scan.paper.format' needs a value: --scan.paper.format=<value>" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_unknown_option()
{
    local exit_code
    local output
    local option

    for option in "--scan.paper.fromat=A3" "--foce" "--x=1" "---force" "--SCAN.PAPER.FORMAT=A3"; do
        exit_code=0
        output="$(_options_parse scan adf out.pdf "${option}" 2>&1)" || exit_code=$?

        assert_same "1" "${exit_code}" "${option}"
        assert_contains "ERROR: Unknown option '${option%%=*}'" "${output}"
    done

    # the known options are listed
    output="$(_options_parse --unknown 2>&1)" || true
    assert_contains "  --force"$'\n' "${output}"
    assert_contains "  --dry-run"$'\n' "${output}"
    assert_contains "  --scan.paper.format=<value>" "${output}"
    assert_contains "  --workflow.paths=<value>" "${output}"
    assert_contains "have to be given after a single --" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_double_dash_ends_the_options()
{
    local exit_code=0

    # after "--" everything is an argument, also texts that start with "--" or look like options
    _options_parse --scan.mode=Gray stamp text in.pdf -- "--draft--" --force --scan.paper.format=A3 out.pdf || exit_code=$?

    assert_same "0" "${exit_code}"
    assert_same "stamp|text|in.pdf|--draft--|--force|--scan.paper.format=A3|out.pdf" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
    assert_same "Gray 1" "${PDFMT_OPTIONS[scan.mode]} ${#PDFMT_OPTIONS[@]}"

    # a second "--" is an argument
    _options_parse -- -- a
    assert_same "--|a" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_help_and_version_are_commands()
{
    local exit_code=0

    _options_parse --help || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "--help" "${PDFMT_ARGS[*]}"

    _options_parse scan --help || exit_code=$?
    assert_same "scan|--help" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"

    _options_parse --version || exit_code=$?
    assert_same "--version" "${PDFMT_ARGS[*]}"

    # single dashes are no options either
    _options_parse -h -v || exit_code=$?
    assert_same "-h|-v" "$(IFS='|'; echo "${PDFMT_ARGS[*]}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_get_and_is_set()
{
    _options_parse --scan.paper.format=A3 --force

    assert_same "0" "$(_option_is_set scan.paper.format; echo $?)"
    assert_same "0" "$(_option_is_set force; echo $?)"
    assert_same "1" "$(_option_is_set scan.mode; echo $?)"
    assert_same "1" "$(_option_is_set dry-run; echo $?)"

    assert_same "A3" "$(_option_get scan.paper.format "A4")"
    assert_same "true" "$(_option_get force)"
    assert_same "Color" "$(_option_get scan.mode "Color")"
    assert_same "" "$(_option_get scan.mode)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_environment_variable_names()
{
    assert_same "PDFMT_SCAN_PAPER_FORMAT" "$(_option_get_env_name scan.paper.format)"
    assert_same "PDFMT_DRY_RUN" "$(_option_get_env_name dry-run)"
    assert_same "PDFMT_FORCE" "$(_option_get_env_name force)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_environment()
{
    export PDFMT_SCAN_PAPER_FORMAT="A3"
    export PDFMT_FORCE="yes"
    export PDFMT_DRY_RUN="no"
    export PDFMT_SCAN_DEVICE=""

    _options_parse scan adf out.pdf

    assert_same "A3" "${PDFMT_OPTIONS[scan.paper.format]}"
    assert_same "true" "${PDFMT_OPTIONS[force]}"
    assert_same "0" "$(_option_is_set dry-run; echo $((1 - $?)))"
    assert_same "0" "$(_option_is_set scan.device; echo $?)"
    assert_same "3" "${#PDFMT_ARGS[@]}"

    # the command line wins over the environment
    _options_parse --scan.paper.format=A5 scan adf out.pdf
    assert_same "A5" "${PDFMT_OPTIONS[scan.paper.format]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_export_environment()
{
    _options_parse --scan.paper.format=A3 --force --workflow.paths="/a b:/c"

    # in a subshell, the exported variables must not leak into the tests
    local output
    output="$( _options_export_environment; env | grep '^PDFMT_' | grep -v -E '^PDFMT_(OPTIONS|ARGS)=' | sort | tr '\n' ';' )"

    assert_same "PDFMT_FORCE=true;PDFMT_SCAN_PAPER_FORMAT=A3;PDFMT_WORKFLOW_PATHS=/a b:/c;" "${output}"

    # a pdfmt call below reads them again
    output="$( _options_export_environment; PDFMT_OPTIONS=(); _options_parse scan adf; echo "${PDFMT_OPTIONS[scan.paper.format]} ${PDFMT_OPTIONS[force]}" )"
    assert_same "A3 true" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_config_keys_match_the_config_functions()
{
    # every key that is read from a config file can be overridden, and every key of the list is read somewhere
    local -a read_keys=()
    # shellcheck disable=SC2016     # "$config_file" is text to search for
    mapfile -t read_keys < <(grep -h -o '_config_get_value "\$config_file" "[^"]*"' "${ROOT_DIR}"/sources/common/config.sh | sed 's/.* "\(.*\)"$/\1/' | sort -u)

    local key
    for key in "${read_keys[@]}"; do
        _option_is_config_key "${key}" || fail "'${key}' is read from a config file, but is not in OPTION_CONFIG_KEYS"
    done

    for key in "${OPTION_CONFIG_KEYS[@]}"; do
        assert_contains "\"${key}\"" "$(cat "${ROOT_DIR}/sources/common/config.sh")"
    done

    assert_same "${#OPTION_CONFIG_KEYS[@]}" "${#read_keys[@]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_are_in_the_bash_completion()
{
    local -r completion="$(cat "${ROOT_DIR}/completions/pdfmt.bash")"

    local key
    for key in "${OPTION_VALUES[@]}" "${OPTION_CONFIG_KEYS[@]}"; do
        assert_contains "--${key}=" "${completion}"
    done

    local flag
    for flag in "${REAL_OPTION_FLAGS[@]}"; do
        assert_contains "--${flag} " "${completion}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_all_options_have_a_description()
{
    local name
    for name in "${REAL_OPTION_FLAGS[@]}" "${OPTION_CONFIG_KEYS[@]}"; do
        assert_not_same "" "${OPTION_DESCRIPTIONS[${name}]:-}" "description of ${name}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_describe()
{
    local exit_code=0
    local output

    output="$(_options_describe scan.paper.format scan.mode)" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "Options (override the settings of the config file for this call):"$'\n'"  --scan.paper.format=<value>  Paper format, e.g. A4, A3 or Letter"$'\n'"  --scan.mode=<value>          Scan mode: Lineart, Gray or Color" "${output}"

    # nothing without options
    assert_same "" "$(_options_describe)"

    # switches are listed without value
    output="$(_options_describe force scan.mode)"
    assert_contains "  --force              Overwrite existing output files" "${output}"
    assert_contains "  --scan.mode=<value>  Scan mode: Lineart, Gray or Color" "${output}"

    # unknown options are a programming error
    exit_code=0
    output="$(_options_describe scan.mode scan.papr.format 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: Unknown option 'scan.papr.format'" "${output}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_option_is_flag()
{
    assert_same "0" "$(_option_is_flag force; echo $?)"
    assert_same "0" "$(_option_is_flag dry-run; echo $?)"

    # settings and unknown names are no switches, also similar names
    assert_same "1" "$(_option_is_flag scan.mode; echo $?)"
    assert_same "1" "$(_option_is_flag unknown; echo $?)"
    assert_same "1" "$(_option_is_flag forc; echo $?)"
    assert_same "1" "$(_option_is_flag ""; echo $?)"

    # without registered switches
    OPTION_FLAGS=()
    assert_same "1" "$(_option_is_flag force; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_load_environment()
{
    export PDFMT_SCAN_MODE="Gray"
    export PDFMT_WORKFLOW_PATHS="/a b:/c"
    export PDFMT_OCR_PLUGIN=""
    export PDFMT_FORCE="1"
    export PDFMT_DRY_RUN="no"
    export PDFMT_UNKNOWN_SETTING="x"

    PDFMT_OPTIONS=()
    PDFMT_OPTIONS["scan.resolution"]="600"

    _options_load_environment

    # settings (also empty ones) and switches that are "1", "true" or "yes"
    assert_same "Gray" "${PDFMT_OPTIONS[scan.mode]}"
    assert_same "/a b:/c" "${PDFMT_OPTIONS[workflow.paths]}"
    assert_same "" "${PDFMT_OPTIONS[ocr.plugin]}"
    assert_same "true" "${PDFMT_OPTIONS[force]}"

    # not a switch value, unknown variables and unset variables are ignored; other options stay
    assert_same "1" "$(_option_is_set dry-run; echo $?)"
    assert_same "1" "$(_option_is_set unknown.setting; echo $?)"
    assert_same "1" "$(_option_is_set scan.device; echo $?)"
    assert_same "600" "${PDFMT_OPTIONS[scan.resolution]}"
    assert_same "5" "${#PDFMT_OPTIONS[@]}"

    # "true" and "yes" switch on, too
    export PDFMT_DRY_RUN="true"
    _options_load_environment
    assert_same "true" "${PDFMT_OPTIONS[dry-run]}"
    export PDFMT_DRY_RUN="yes"
    PDFMT_OPTIONS=()
    _options_load_environment
    assert_same "true" "${PDFMT_OPTIONS[dry-run]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_parse_option()
{
    local exit_code=0
    local output

    PDFMT_OPTIONS=()

    # a setting with a value, an empty value and a value with "="
    _options_parse_option "--scan.mode=Gray" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "Gray" "${PDFMT_OPTIONS[scan.mode]}"

    _options_parse_option "--scan.device=" || exit_code=$?
    assert_same "" "${PDFMT_OPTIONS[scan.device]}"
    assert_same "0" "$(_option_is_set scan.device; echo $?)"

    _options_parse_option "--workflow.paths=/a=b:/c" || exit_code=$?
    assert_same "/a=b:/c" "${PDFMT_OPTIONS[workflow.paths]}"

    # a switch
    _options_parse_option "--force" || exit_code=$?
    assert_same "true" "${PDFMT_OPTIONS[force]}"
    assert_same "0" "${exit_code}"
    assert_same "4" "${#PDFMT_OPTIONS[@]}"

    # wrong usage and unknown options are errors and change nothing
    exit_code=0
    output="$(_options_parse_option "--dry-run=1" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The option '--dry-run' does not take a value" "${output}"

    exit_code=0
    output="$(_options_parse_option "--scan.resolution" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The option '--scan.resolution' needs a value: --scan.resolution=<value>" "${output}"

    exit_code=0
    output="$(_options_parse_option "--unknown=1" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "ERROR: Unknown option '--unknown'" "${output}"

    assert_same "4" "${#PDFMT_OPTIONS[@]}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_option_takes_value()
{
    assert_same "0" "$(_option_takes_value password-file; echo $?)"
    assert_same "0" "$(_option_takes_value scan.mode; echo $?)"
    assert_same "1" "$(_option_takes_value force; echo $?)"
    assert_same "1" "$(_option_takes_value unknown; echo $?)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_options_password_file()
{
    local exit_code=0 output

    _options_parse extract odd in.pdf out.pdf --password-file=secret.txt
    assert_same "secret.txt" "${PDFMT_OPTIONS[password-file]}"

    export PDFMT_PASSWORD_FILE="/from/env"
    _options_parse extract odd in.pdf out.pdf
    assert_same "/from/env" "${PDFMT_OPTIONS[password-file]}"
    unset PDFMT_PASSWORD_FILE

    output="$(_options_parse --password-file 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: The option '--password-file' needs a value: --password-file=<value>" "${output}"

    # there is no option for the password itself, arguments can be seen by other users
    exit_code=0
    output="$(_options_parse --password=topsecret 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Unknown option '--password'" "${output}"
    assert_not_contains "topsecret" "${output}"
}
