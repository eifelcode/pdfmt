function command_rotate()
{
    _qpdf_assert_supported_version || return $?

    local -r command="${1:-}"
    [[ -n "${command}" ]] && shift

    case "${command}" in
        all) command_rotate_all "$@" ;;
        even) command_rotate_even "$@" ;;
        odd) command_rotate_odd "$@" ;;
        range) command_rotate_range "$@" ;;

        help|--help|-h|'') command_rotate_help "$@" ;;
        *)  _log_error "Unknown command '$command'"; return 1; ;;
    esac
}
