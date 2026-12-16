function command_security()
{
    _qpdf_assert_supported_version || return $?

    local -r command="${1:-}"
    [[ -n "${command}" ]] && shift

    case "${command}" in
        remove) command_security_remove "$@" ;;
        set) command_security_set "$@" ;;
        show) command_security_show "$@" ;;

        help|--help|-h|'') command_security_help "$@" ;;
        *)  _log_error "Unknown command '$command'"; return 1; ;;
    esac
}
