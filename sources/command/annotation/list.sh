function command_annotation_list()
{
    if (( $# < 1 )); then
        _usage $# password-file <<TEXT
List all annotation types present in a PDF document

Usage:
  pdfmt annotation list <input file>

Examples:
  pdfmt annotation list input.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _qpdf_assert_supported_version || return $?
    _assert_is_installed jq || return $?
    _assert_is_file "${input_file}" || return $?
    _pdf_open_inputs read "${input_file}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    local annots
    annots=$(_qpdf_json "${PDF_FILE}" | jq -r '
        ..
        | objects
        | select(."/Type"? == "/Annot")
        | ."/Subtype"?
        | select(. != null)
    ' 2>/dev/null)

    if [[ -z "${annots}" ]]; then
        echo "No annotations found in '${input_file}'."
        return 0
    fi

    echo "Annotations found in '${input_file}':"
    echo "${annots}" \
        | sed 's/^\///' \
        | sort \
        | uniq -c \
        | awk '{printf "  - %-15s (count: %d)\n", $2, $1}'
}
