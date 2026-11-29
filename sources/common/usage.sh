#######################################################################################################################
# Prints the usage text of a command, which is read from STDIN.
#
# - Called without any argument the text is a help request: it is written to STDOUT, the exit code is 0.
# - Called with some, but not all required arguments the call is wrong: "ERROR: Missing arguments" and the text are
#   written to STDERR, the exit code is 1. Scripts and workflows can detect the incomplete call this way.
#
# The options the command understands (settings of the config files, see options.sh) are listed below the text, with
# a description.
#
# Usage:
#   if (( $# < 2 )); then
#       _usage $# scan.device scan.mode <<TEXT
#   Usage: pdfmt foo <input file> <output file>
#   TEXT
#       return $?
#   fi
#
# Arguments:
#   $1: Number of arguments the user gave to the command
#   $@: (optional) Names of the options of the command
#   STDIN: The usage text
# Outputs:
#   The usage text to STDOUT (help request) or STDERR (missing arguments)
# Returns:
#   0 for a help request, 1 for missing arguments
#######################################################################################################################
function _usage()
{
    local -r num_args="${1:-0}"
    shift || true

    # the options of the command, below the usage text
    local options_text=""
    if (( $# > 0 )); then
        options_text="$(_options_describe "$@")" || return 1
    fi

    if (( num_args == 0 )); then
        cat
        [[ -z "${options_text}" ]] || printf '%s\n\n' "${options_text}"
        return 0
    fi

    _log_error "Missing arguments"
    cat >&2
    [[ -z "${options_text}" ]] || printf '%s\n\n' "${options_text}" >&2
    return 1
}
