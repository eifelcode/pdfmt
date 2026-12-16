function command_ocr_add()
{
    if (( $# < 2 )); then
        _usage $# ocr.language ocr.plugin password-file force <<TEXT
Add an OCR text layer to a PDF document

Usage:
  pdfmt ocr add <input file> <output file>

Examples:
  pdfmt ocr add input.pdf output.pdf

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    _config_load_ocr

    local -r input_file="${1:-}"
    local -r output_file="${2:-}"
    local -r language="${OCR_LANGUAGE:-eng}"
    local -r plugin="${OCR_PLUGIN:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_installed ocrmypdf || return $?
    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?

    # Language codes of Tesseract: three letters, optionally with a script (chi_sim, deu_frak). Tesseract can combine
    # several languages with "+" (deu+eng). The OCRmyPDF plugins (RapidOCR, ...) use only one language code.
    local -r language_code='[a-z]{3}(_[a-z]+)*'
    local -r please_check="Please check ~/.config/pdfmt/ocr.conf"
    if [[ -n "${plugin}" && "${plugin}" != "tesseract" ]]; then
        if [[ "${language}" == *+* ]]; then
            _log_error "Several languages ('${language}') can only be used with Tesseract, the plugin '${plugin}' uses a single language code, e.g. deu. ${please_check}"
            return 1
        fi
        _assert_matches_regex "^${language_code}\$" "${language}" "Invalid language format: ${language} (expected a language code like eng, deu or chi_sim). ${please_check}" || return $?
    else
        _assert_matches_regex "^${language_code}(\\+${language_code})*\$" "${language}" "Invalid language format: ${language} (expected language codes like eng or chi_sim, several of them joined with +, e.g. deu+eng). ${please_check}" || return $?
    fi

    # Tesseract is built into OCRmyPDF, it is no plugin that could be checked (or passed with --plugin)
    if [[ -n "${plugin}" && "${plugin}" != "tesseract" ]]; then
        if ! ocrmypdf --plugin "${plugin}" --help &>/dev/null; then
            _log_error "OCRmyPDF plugin is not installed or invalid: '${plugin}'" >&2
            return 1
        fi
    fi


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    _pdf_open_inputs write "${input_file}" || return $?

    # Skip OCR if the PDF already contains extractable text.
    # Extract text stream and test if at least one alphanumeric character exists.
    # The output file is still created (as a copy), so callers can rely on it existing.
    if pdftotext -enc UTF-8 "${PDF_FILE}" - 2>/dev/null | grep -q '[[:alnum:]]'; then
        cp -- "${input_file}" "${output_file}"
        return $?
    fi

    # build options
    local opts=(-l "${language}")
    if [[ -n "${plugin}" && "${plugin}" != "tesseract" ]]; then
        opts+=(--plugin "${plugin}")
    fi

    _pdf_output_begin "${output_file}"
    ocrmypdf "${opts[@]}" "${PDF_FILE}" "${PDF_OUTPUT}" || return $?
    _pdf_output_finish "${output_file}"
}
