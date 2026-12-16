function main()
{
    set -euo pipefail

    # Clean up on every exit. For signals, exit explicitly (128 + signal number) so the script
    # does not continue running after the trap handler returned; the EXIT trap then does the cleanup.
    trap _cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    # Options (--<setting>=<value>, ...) can be anywhere, they are removed from the arguments
    _options_parse "$@" || return $?
    set -- ${PDFMT_ARGS[@]+"${PDFMT_ARGS[@]}"}

    # Check core dependencies for PDF manipulation
    _assert_is_installed awk
    _assert_is_installed basename
    _assert_is_installed cat
    _assert_is_installed cut
    _assert_is_installed find
    _assert_is_installed grep
    _assert_is_installed head
    _assert_is_installed mktemp
    _assert_is_installed sed
    _assert_is_installed seq
    _assert_is_installed sort
    _assert_is_installed tr
    _assert_is_installed xargs

    local -r command="${1:-}"
    [[ -n "${command}" ]] && shift

    case "${command}" in
        annotation) command_annotation "$@" ;;
        extract) command_extract "$@" ;;
        merge) command_merge "$@" ;;
        ocr) command_ocr "$@" ;;
        remove) command_remove "$@" ;;
        rotate) command_rotate "$@" ;;
        scan) command_scan "$@" ;;
        security) command_security "$@" ;;
        sort) command_sort "$@" ;;
        split) command_split "$@" ;;
        stamp) command_stamp "$@" ;;
        workflow) command_workflow "$@" ;;

        version|--version|-v) command_version "$@" ;;
        help|--help|-h|'') command_help "$@" ;;
        *)  _log_error "Unknown command '$command'"; return 1; ;;
    esac
}
