function command_split_all()
{
    if (( $# < 1 )); then
        _usage $# password-file force <<TEXT
Split a PDF into separate files, one for each page

Usage:
  pdfmt split all <input file> [output prefix]

Examples:
  pdfmt split all input.pdf
  pdfmt split all input.pdf prefix_

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r output_prefix="${2:-$(basename "${input_file%.*}")_}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_file "${input_file}" || return $?
    _pdf_open_inputs write "${input_file}" || return $?

    local -r num_pages="$(_pdf_get_num_pages "${PDF_FILE}")"
    for ((i=1; i<=num_pages; i++)); do
        local output_file="${output_prefix}${i}.pdf"

        _assert_is_not_file "${output_file}" || return $?
    done


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    _pdf_output_split "${output_prefix}" 1 "${num_pages}" || return $?

    for ((i=1; i<=num_pages; i++)); do
        _log_info "Created ${output_prefix}${i}.pdf with page ${i}"
    done
}
