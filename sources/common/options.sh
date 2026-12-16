# Options of pdfmt, which can be given before or after the command:
#
#   pdfmt scan adf out.pdf --scan.paper.format=A3        override a setting of the config files for this call
#   pdfmt --scan.paper.format=A3 scan adf out.pdf        (the same)
#   pdfmt stamp text in.pdf -- "--text" out.pdf          "--" ends the options, everything behind is an argument
#
# They are collected once in main (see _options_parse) and removed from the arguments, so the commands do not have to
# parse them. _config_get_value reads overridden settings from here.
#
# The same options can be given as environment variables: PDFMT_<NAME> with the name in upper case and "." and "-"
# replaced by "_" (e.g. PDFMT_SCAN_PAPER_FORMAT=A3). Overrides given to pdfmt are passed to workflow scripts this way,
# so pdfmt calls inside of a workflow use them too. Options on the command line win over the environment.

# Switches: options without a value (e.g. --force). A switch is only listed when a command implements it.
OPTION_FLAGS=(
    ask
    force
)

# Settings of the config files that can be overridden by --<key>=<value>. Every key read by the config functions has to be
# listed here (a test checks that) and in the Bash completion.
OPTION_CONFIG_KEYS=(
    ocr.language
    ocr.plugin
    scan.device
    scan.mode
    scan.paper.format
    scan.resolution
    scan.source.adf
    scan.source.flatbed
    stamp.text.font
    stamp.text.font.color
    stamp.text.font.size
    stamp.text.margin
    stamp.text.position
    stamp.text.shadow
    workflow.paths
)

# Options with a value that are no settings of the config files (e.g. --password-file=<file>)
OPTION_VALUES=(
    owner-password-file
    password-file
    user-password-file
)

# Short descriptions of all options (for the help); every option of the lists above needs one (a test checks that)
declare -gA OPTION_DESCRIPTIONS=()
OPTION_DESCRIPTIONS["ask"]="Ask for the new passwords in the terminal"
OPTION_DESCRIPTIONS["owner-password-file"]="File with the new owner password (alternative: PDFMT_OWNER_PASSWORD)"
OPTION_DESCRIPTIONS["user-password-file"]="File with the new user password to open the file (alternative: PDFMT_USER_PASSWORD)"
OPTION_DESCRIPTIONS["force"]="Overwrite existing output files"
OPTION_DESCRIPTIONS["password-file"]="File with the password of protected input files (alternative: PDFMT_PASSWORD)"
OPTION_DESCRIPTIONS["ocr.language"]="Language code(s) of the text recognition, e.g. eng or deu+eng (several: Tesseract only)"
OPTION_DESCRIPTIONS["ocr.plugin"]="OCRmyPDF plugin, e.g. ocrmypdf_rapidocr (default: Tesseract)"
OPTION_DESCRIPTIONS["scan.device"]="Scanner device (see: scanimage -L)"
OPTION_DESCRIPTIONS["scan.mode"]="Scan mode: Lineart, Gray or Color"
OPTION_DESCRIPTIONS["scan.paper.format"]="Paper format, e.g. A4, A3 or Letter"
OPTION_DESCRIPTIONS["scan.resolution"]="Resolution in DPI, e.g. 300"
OPTION_DESCRIPTIONS["scan.source.adf"]="Name of the scanner source of the document feeder (ADF)"
OPTION_DESCRIPTIONS["scan.source.flatbed"]="Name of the scanner source of the flatbed"
OPTION_DESCRIPTIONS["stamp.text.font"]="Font of the stamp text, e.g. Helvetica-Bold or Times-Roman (no TTF fonts)"
OPTION_DESCRIPTIONS["stamp.text.font.color"]="Color of the stamp text as #RRGGBB"
OPTION_DESCRIPTIONS["stamp.text.font.size"]="Font size of the stamp text in points"
OPTION_DESCRIPTIONS["stamp.text.margin"]="Distance of the stamp text to the edges in points"
OPTION_DESCRIPTIONS["stamp.text.position"]="Position: topleft, topright, bottomleft, bottomright or center"
OPTION_DESCRIPTIONS["stamp.text.shadow"]="Shadow behind the stamp text: yes or no"
OPTION_DESCRIPTIONS["workflow.paths"]="Directories with workflow scripts, separated by :"

# Options of this call: name => value ("true" for switches)
declare -gA PDFMT_OPTIONS=()

# The arguments without options
declare -ga PDFMT_ARGS=()

#######################################################################################################################
# Prints the name of the environment variable of an option (e.g. scan.paper.format => PDFMT_SCAN_PAPER_FORMAT).
#
# Arguments:
#   $1: Name of the option
#######################################################################################################################
function _option_get_env_name()
{
    local name="${1^^}"
    name="${name//[.-]/_}"

    echo "PDFMT_${name}"
}

#######################################################################################################################
# Asserts that the given name is the name of a switch (see OPTION_FLAGS).
#
# Arguments:
#   $1: Name of the option
# Returns:
#   0 if it is a switch, 1 otherwise
#######################################################################################################################
function _option_is_flag()
{
    local flag
    for flag in ${OPTION_FLAGS[@]+"${OPTION_FLAGS[@]}"}; do
        [[ "${flag}" == "${1}" ]] && return 0
    done

    return 1
}

#######################################################################################################################
# Asserts that the given name is a setting that can be overridden (see OPTION_CONFIG_KEYS).
#
# Arguments:
#   $1: Name of the option
# Returns:
#   0 if it is a setting, 1 otherwise
#######################################################################################################################
function _option_is_config_key()
{
    local key
    for key in "${OPTION_CONFIG_KEYS[@]}"; do
        [[ "${key}" == "${1}" ]] && return 0
    done

    return 1
}

#######################################################################################################################
# Asserts that the given name is an option with a value: a setting that can be overridden or one of OPTION_VALUES.
#
# Arguments:
#   $1: Name of the option
# Returns:
#   0 if the option takes a value, 1 otherwise
#######################################################################################################################
function _option_takes_value()
{
    local name
    for name in "${OPTION_VALUES[@]}" "${OPTION_CONFIG_KEYS[@]}"; do
        [[ "${name}" == "${1}" ]] && return 0
    done

    return 1
}

#######################################################################################################################
# Checks whether an option is set (a switch was given or a setting was overridden).
#
# Usage:
#   if _option_is_set force; then ...
#
# Arguments:
#   $1: Name of the option
# Returns:
#   0 if the option is set, 1 otherwise
#######################################################################################################################
function _option_is_set()
{
    [[ -n "${PDFMT_OPTIONS[${1}]+x}" ]]
}

#######################################################################################################################
# Prints the value of an option ("true" for a switch).
#
# Usage:
#   format="$(_option_get scan.paper.format "A4")"
#
# Arguments:
#   $1: Name of the option
#   $2: (optional) Default value if the option is not set
# Outputs:
#   The value
#######################################################################################################################
function _option_get()
{
    if _option_is_set "${1}"; then
        printf '%s\n' "${PDFMT_OPTIONS[${1}]}"
    else
        printf '%s\n' "${2:-}"
    fi
}

#######################################################################################################################
# Reads the options from the environment variables (see the description at the top of this file).
#######################################################################################################################
function _options_load_environment()
{
    local name
    local variable

    for name in "${OPTION_VALUES[@]}" "${OPTION_CONFIG_KEYS[@]}"; do
        variable="$(_option_get_env_name "${name}")"
        if [[ -n "${!variable+x}" ]]; then
            PDFMT_OPTIONS["${name}"]="${!variable}"
        fi
    done

    for name in ${OPTION_FLAGS[@]+"${OPTION_FLAGS[@]}"}; do
        variable="$(_option_get_env_name "${name}")"
        case "${!variable:-}" in
            1|true|yes) PDFMT_OPTIONS["${name}"]="true" ;;
        esac
    done
}

#######################################################################################################################
# Exports the options of this call as environment variables, so that programs started by pdfmt (workflow scripts, which
# call pdfmt again) use them too.
#######################################################################################################################
function _options_export_environment()
{
    local name
    for name in "${!PDFMT_OPTIONS[@]}"; do
        export "$(_option_get_env_name "${name}")=${PDFMT_OPTIONS[${name}]}"
    done
}

#######################################################################################################################
# Handles one argument that starts with "--" (internal function of _options_parse).
#
# Arguments:
#   $1: The argument
# Outputs:
#   Outputs a message to STDERR if the option is unknown or used wrongly
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _options_parse_option()
{
    local name="${1#--}"
    local value=""
    local has_value=false

    if [[ "${name}" == *=* ]]; then
        value="${name#*=}"
        name="${name%%=*}"
        has_value=true
    fi

    if _option_is_flag "${name}"; then
        if [[ "${has_value}" == true ]]; then
            _log_error "The option '--${name}' does not take a value"
            return 1
        fi
        PDFMT_OPTIONS["${name}"]="true"

    elif _option_takes_value "${name}"; then
        if [[ "${has_value}" == false ]]; then
            _log_error "The option '--${name}' needs a value: --${name}=<value>"
            return 1
        fi
        PDFMT_OPTIONS["${name}"]="${value}"

    else
        local known=""
        local option
        for option in ${OPTION_FLAGS[@]+"${OPTION_FLAGS[@]}"}; do
            known+=$'\n'"  --${option}"
        done
        for option in "${OPTION_VALUES[@]}" "${OPTION_CONFIG_KEYS[@]}"; do
            known+=$'\n'"  --${option}=<value>"
        done

        _log_error "Unknown option '--${name}'. Known options:${known}"$'\n'"Arguments that start with -- have to be given after a single --."
        return 1
    fi
}

#######################################################################################################################
# Separates the options from the other arguments, wherever they are on the command line. The options (see
# PDFMT_OPTIONS) can come from the environment and from the command line; the command line wins. The other arguments
# are written to PDFMT_ARGS.
#
# Every argument that starts with "--" is an option, up to a single "--" (it is dropped, all following arguments are
# no options). Only "--help" and "--version" are no options, they are commands.
#
# Usage:
#   _options_parse "$@" || return $?
#   set -- ${PDFMT_ARGS[@]+"${PDFMT_ARGS[@]}"}
#
# Arguments:
#   $@: The arguments of pdfmt
# Outputs:
#   Outputs a message to STDERR if an option is unknown or used wrongly
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _options_parse()
{
    PDFMT_ARGS=()
    PDFMT_OPTIONS=()

    _options_load_environment

    local options_allowed=true
    local argument
    for argument in "$@"; do
        if [[ "${options_allowed}" == true ]]; then
            if [[ "${argument}" == "--" ]]; then
                options_allowed=false
                continue
            fi

            if [[ "${argument}" == --* && "${argument}" != "--help" && "${argument}" != "--version" ]]; then
                _options_parse_option "${argument}" || return $?
                continue
            fi
        fi

        PDFMT_ARGS+=("${argument}")
    done
}

#######################################################################################################################
# Prints the "Options" section of a help text for the given options: the option with its description, one per line.
#
# Usage:
#   _options_describe scan.device scan.paper.format
#
# Arguments:
#   $@: Names of the options (switches or settings)
# Outputs:
#   - Outputs a message to STDERR if an option is unknown
#   - The section; nothing if no option is given
# Returns:
#   0 on success, 1 for an unknown option
#######################################################################################################################
function _options_describe()
{
    (( $# > 0 )) || return 0

    local name
    local label
    local width=0
    local -a labels=()
    for name in "$@"; do
        if _option_is_flag "${name}"; then
            label="--${name}"
        elif _option_takes_value "${name}"; then
            label="--${name}=<value>"
        else
            _log_error "Unknown option '${name}'"
            return 1
        fi

        labels+=("${label}")
        (( ${#label} > width )) && width="${#label}"
    done

    echo "Options (override the settings of the config file for this call):"

    local index=0
    for name in "$@"; do
        printf '  %-*s  %s\n' "${width}" "${labels[index]}" "${OPTION_DESCRIPTIONS[${name}]:-}"
        index=$(( index + 1 ))
    done
}
