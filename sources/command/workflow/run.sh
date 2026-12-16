function command_workflow_run()
{
    if (( $# < 1 )); then
        _usage $# workflow.paths password-file <<TEXT
Runs a workflow script

Usage:
  pdfmt workflow run <workflow name> [arguments]

Protected PDF files work in workflows too: the password of --password-file or PDFMT_PASSWORD is used by all pdfmt
calls of the script. Without one, you are asked once if an argument is a protected file.

Examples:
  pdfmt workflow run echo document.pdf

TEXT
        return $?
    fi

    # Load
    # -----------------------------------------------------------------------------------------------------------------
    _config_load_workflow

    local -r workflow_name="$1"
    shift


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _workflow_assert_valid_name "${workflow_name}" || return $?

    local -r workflow_file="$(_workflow_find "${workflow_name}")"
    _assert_is_not_empty "${workflow_file}" "No executable workflow found with name: ${workflow_name}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # pdfmt calls inside of the workflow use the options and the password of this call too
    _pdf_password_prepare_workflow "$@" || return $?
    _options_export_environment

    # exec replaces pdfmt, so the cleanup on exit would not run
    _cleanup

    exec "${workflow_file}" "$@"
}
