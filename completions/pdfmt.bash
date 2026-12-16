#!/usr/bin/env bash
# =====================================================================================================================
# Bash completion for pdfmt commands.
#
# =====================================================================================================================
function _pdfmt_completions()
{
    local current="${COMP_WORDS[COMP_CWORD]}"

    # Options, which can be anywhere (they are the same as in sources/common/options.sh)
    if [[ "$current" == --* ]]; then
        local options="--ask --force --owner-password-file= --password-file= --user-password-file= --ocr.language= --ocr.plugin= --scan.device= --scan.mode= --scan.paper.format="
        options+=" --scan.resolution= --scan.source.adf= --scan.source.flatbed= --stamp.text.font="
        options+=" --stamp.text.font.color= --stamp.text.font.size= --stamp.text.margin= --stamp.text.position="
        options+=" --stamp.text.shadow= --workflow.paths="
        mapfile -t COMPREPLY < <(compgen -W "$options" -- "$current")
        compopt -o nospace 2>/dev/null || true
        return 0
    fi

    # Level 1: Main commands
    if [[ "$COMP_CWORD" -eq 1 ]]; then
        local commands="annotation extract merge ocr remove rotate scan security sort split stamp version workflow help"
        mapfile -t COMPREPLY < <(compgen -W "$commands" -- "$current")
        return 0
    fi

    # Level 2: Sub commands
    if [[ "$COMP_CWORD" -eq 2 ]]; then
        case "${COMP_WORDS[1]}" in
            annotation) mapfile -t COMPREPLY < <(compgen -W "help list remove show" -- "$current") ;;
            extract)    mapfile -t COMPREPLY < <(compgen -W "even odd range help" -- "$current") ;;
            merge)      mapfile -t COMPREPLY < <(compgen -W "all duplex insert help" -- "$current") ;;
            ocr)        mapfile -t COMPREPLY < <(compgen -W "add exists remove show help" -- "$current") ;;
            remove)     mapfile -t COMPREPLY < <(compgen -W "even odd range help" -- "$current") ;;
            rotate)     mapfile -t COMPREPLY < <(compgen -W "all even odd range help" -- "$current") ;;
            scan)       mapfile -t COMPREPLY < <(compgen -W "adf flatbed help" -- "$current") ;;
            security)   mapfile -t COMPREPLY < <(compgen -W "remove set show help" -- "$current") ;;
            sort)       mapfile -t COMPREPLY < <(compgen -W "duplex move random reverse swap help" -- "$current") ;;
            split)      mapfile -t COMPREPLY < <(compgen -W "all length range help" -- "$current") ;;
            stamp)      mapfile -t COMPREPLY < <(compgen -W "text help" -- "$current") ;;
            workflow)   mapfile -t COMPREPLY < <(compgen -W "info list run help" -- "$current") ;;
        esac
        return 0
    fi

    # Level 3+: Completion of PDF files, and of directories to get to the files inside of them
    mapfile -t COMPREPLY < <(compgen -f -X '!*.[pP][dD][fF]' -- "$current"; compgen -d -- "$current")
    compopt -o filenames 2>/dev/null || true
}

complete -F _pdfmt_completions pdfmt
