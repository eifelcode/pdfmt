# =====================================================================================================================
# Removing the text layer that OCRmyPDF and Tesseract put over a scan.
#
# Tesseract and OCRmyPDF up to version 16 write the recognized text invisible with a font that has no glyphs:
# GlyphLessFont. A page that uses this font and no other font therefore contains no other text, and all of its text
# objects (BT ... ET) can be removed without changing how the page looks.
#
# OCRmyPDF 17 uses real fonts (NotoSans, Occulta) and makes the text invisible with the text render mode 3 ("3 Tr").
# Such a font can also be the font of normal text, so here text is only removed from content in which all text is
# invisible.
#
# Pages with any other font are never touched.
#
# Where the text is stored differs: OCRmyPDF writes a form XObject, with the conversion to PDF/A (the default) the text
# is part of the content of the page. So the content of the pages and of their forms is checked.
# =====================================================================================================================

# Number of content streams from which _pdf_ocr_remove has removed text
PDF_OCR_REMOVED=0

#######################################################################################################################
# Prints the text of the pages of a PDF file, without the text of annotations (a comment on a scan is no text of the
# scan, but pdftotext prints it). Every page ends with a form feed.
#
# Arguments:
#   $1: PDF file (not protected)
# Outputs:
#   The text in UTF-8
#######################################################################################################################
function _pdf_ocr_page_text()
{
    local file="${1}"

    _pdf_work_dir_create || return 1
    local -r structure_file="${PDF_WORK_DIR}/text-structure.json"
    local -r update_file="${PDF_WORK_DIR}/text-update.json"
    local -r plain_file="${PDF_WORK_DIR}/text.pdf"

    # If the annotations can not be removed (e.g. a damaged file), the text is read from the file as it is.
    if _qpdf_run --json=2 --json-key=qpdf "${file}" > "${structure_file}" 2>/dev/null \
        && jq '.qpdf as [$head, $objects]
            | { qpdf: [ $head, ( $objects
                | with_entries(select(.value.value? | objects | .["/Type"] == "/Page" and has("/Annots")))
                | map_values(del(.value["/Annots"])) ) ] }' "${structure_file}" > "${update_file}" 2>/dev/null \
        && jq -e '.qpdf[1] != {}' "${update_file}" >/dev/null 2>&1 \
        && _qpdf_run "${file}" "${plain_file}" "--update-from-json=${update_file}" 2>/dev/null; then
        file="${plain_file}"
    fi

    pdftotext -enc UTF-8 "${file}" - 2>/dev/null
}

#######################################################################################################################
# Checks whether a page of a PDF file has annotations.
#
# Arguments:
#   $1: PDF file (not protected)
# Returns:
#   0 if there are annotations (or the file can not be checked, so callers stay on the safe side), 1 otherwise
#######################################################################################################################
function _pdf_ocr_has_annotations()
{
    local structure
    structure="$(_qpdf_run --json=2 --json-key=qpdf "${1}" 2>/dev/null)" || return 0

    local exit_code=0
    jq -e '.qpdf[1] as $objects
        | any($objects[] | .value? | objects | select(.["/Type"] == "/Page") | .["/Annots"] // []
              | if type == "string" then $objects["obj:" + .].value else . end;
              length > 0)' <<< "${structure}" >/dev/null || exit_code=$?

    (( exit_code != 1 ))
}

#######################################################################################################################
# Prints the references of the content streams (of the pages and of their forms) of all pages that use only fonts of
# an OCR text layer. If GlyphLessFont is not the only font, the reference is followed by "invisible": text may only be
# removed from such a stream if all of it is invisible.
#
# Arguments:
#   $1: Structure of the PDF file (qpdf --json=2 --json-key=qpdf)
# Outputs:
#   One reference per line, e.g. "12 0 R" or "13 0 R invisible"
#######################################################################################################################
function _pdf_ocr_streams()
{
    jq -r '.qpdf[1] as $objects
        | def resolve:
            if type == "string" and test("^[0-9]+ [0-9]+ R$") then
                ($objects["obj:" + .] | if has("stream") then .stream.dict else .value end)
            else . end;
          def resources: .["/Resources"] | resolve | objects;
          def forms($depth):
            select($depth < 10)
            | (resources | .["/XObject"] // {} | resolve | to_entries[] | .value) as $reference
            | ($reference | resolve) as $form
            | select($form["/Subtype"] == "/Form")
            | $reference, ($form | forms($depth + 1));
          def fonts: resources | .["/Font"] // {} | resolve | to_entries[] | .value | resolve | .["/BaseFont"] // "";
          [ $objects[] | .value? | objects | select(.["/Type"] == "/Page")
            | . as $page
            | [ forms(0) ] as $forms
            | [ fonts, ($forms[] | resolve | fonts) ] as $fonts
            | select(($fonts | length) > 0 and all($fonts[]; test("^/([A-Z]{6}\\+)?(GlyphLessFont|Occulta|NotoSans.*)$")))
            | (if all($fonts[]; test("GlyphLessFont$")) then "" else " invisible" end) as $kind
            | ((.["/Contents"] // empty | resolve | if type == "array" then .[] else $page["/Contents"] end), $forms[])
            | . + $kind
          ] | unique[]' "${1}"
}

#######################################################################################################################
# Prints the given content stream without its text objects (BT ... ET), as escape sequences for "printf %b" (the stream
# is binary data).
#
# Arguments:
#   $1: File with the decoded content stream
#   $2: "invisible" to remove the text only if all of it is invisible (optional)
# Returns:
#   0 if text objects were removed
#   3 if the stream contains something unexpected (an inline image, a text object without end)
#   4 if the stream contains no text objects
#   5 if the stream contains visible text and only invisible text should be removed
#######################################################################################################################
function _pdf_ocr_strip_text_objects()
{
    local invisible_only=0
    [[ "${2:-}" != "invisible" ]] || invisible_only=1

    od -An -v -tu1 "${1}" | LC_ALL=C awk -v invisible_only="${invisible_only}" '
        function is_delimiter(c) {
            return c == 0 || c == 9 || c == 10 || c == 12 || c == 13 || c == 32 \
                || c == 37 || c == 40 || c == 41 || c == 47 || c == 60 || c == 62 || c == 91 || c == 93
        }
        function is_operator(i, length_of_operator) {
            return (i == 0 || is_delimiter(byte[i - 1])) \
                && (i + length_of_operator >= n || is_delimiter(byte[i + length_of_operator]))
        }
        # the text render mode that is set by the operator Tr at position i, -1 if it can not be read
        function render_mode(i,    j) {
            for (j = i - 1; j > 0 && is_delimiter(byte[j]); j--);
            if (byte[j] < 48 || byte[j] > 55 || (j > 0 && !is_delimiter(byte[j - 1]))) return -1
            return byte[j] - 48
        }
        function keep(from, to,    k) {
            for (k = from; k < to; k++) printf "\\0%03o", byte[k]
        }
        { for (f = 1; f <= NF; f++) byte[n++] = $f + 0 }
        END {
            start = 0
            mode = 0
            saved = 0
            for (i = 0; i < n; i++) {
                c = byte[i]

                # a name like /BT is no operator
                if (c == 47) { while (i + 1 < n && !is_delimiter(byte[i + 1])) i++; continue }

                # comment, string (with escapes and nested parentheses), hex string
                if (c == 37) { while (i < n && byte[i] != 10 && byte[i] != 13) i++; continue }
                if (c == 40) {
                    depth = 1
                    while (depth > 0 && ++i < n) {
                        if (byte[i] == 92) i++
                        else if (byte[i] == 40) depth++
                        else if (byte[i] == 41) depth--
                    }
                    continue
                }
                if (c == 60 && byte[i + 1] != 60) { while (i < n && byte[i] != 62) i++; continue }

                # operators that change or use the render mode: q, Q, Tr and the ones that show text (Tj, TJ, quotes)
                if (invisible_only) {
                    if (c == 113 && is_operator(i, 1)) { modes[saved++] = mode; continue }
                    if (c == 81 && is_operator(i, 1)) { if (saved > 0) mode = modes[--saved]; continue }
                    if (c == 84 && byte[i + 1] == 114 && is_operator(i, 2)) { mode = render_mode(i); i++; continue }
                    shows = (c == 84 && (byte[i + 1] == 106 || byte[i + 1] == 74) && is_operator(i, 2)) \
                        || ((c == 39 || c == 34) && is_operator(i, 1))
                    if (shows && mode != 3) { failed = 1; exit 5 }
                }

                # operators with two letters: BI, BT, ET
                if (!is_operator(i, 2)) continue
                if (c == 66 && byte[i + 1] == 73) { failed = 1; exit 3 }
                if (c == 66 && byte[i + 1] == 84 && !inside) {
                    keep(start, i); printf "\\0012"
                    inside = 1; found = 1; i++; continue
                }
                if (c == 69 && byte[i + 1] == 84 && inside) { inside = 0; start = i + 2; i++ }
            }
            if (failed || inside) exit 3
            if (!found) exit 4
            keep(start, n)
        }'
}

#######################################################################################################################
# Removes the OCR text layer of OCRmyPDF or Tesseract from a PDF file. Sets PDF_OCR_REMOVED; if it is 0, there was nothing
# to remove and no output file is written.
#
# Arguments:
#   $1: Input file (not protected)
#   $2: Output file
# Returns:
#   0 on success (also if there was nothing to remove), 1 on failure
#######################################################################################################################
function _pdf_ocr_remove()
{
    local -r input_file="${1}"
    local -r output_file="${2}"

    PDF_OCR_REMOVED=0
    _pdf_work_dir_create || return 1

    local -r structure_file="${PDF_WORK_DIR}/structure.json"
    local -r stream_file="${PDF_WORK_DIR}/stream"
    local -r objects_file="${PDF_WORK_DIR}/objects"
    # read by qpdf, so it needs one of the extensions that are allowed by AppArmor (see pdf_protection.sh)
    local -r update_file="${PDF_WORK_DIR}/update.json"

    _qpdf_run --json=2 --json-key=qpdf "${input_file}" > "${structure_file}" || {
        _log_error "Failed to read the structure of '${input_file}'"
        return 1
    }

    local references
    references="$(_pdf_ocr_streams "${structure_file}")" || {
        _log_error "Failed to search the OCR text layer of '${input_file}'"
        return 1
    }

    : > "${objects_file}"

    local object generation kind reference escaped exit_code
    while read -r object generation _ kind; do
        [[ -n "${object}" ]] || continue
        reference="${object} ${generation} R"

        _qpdf_run "--show-object=${object},${generation}" --filtered-stream-data "${input_file}" > "${stream_file}" || {
            _log_error "Failed to read the content of '${input_file}'"
            return 1
        }

        exit_code=0
        escaped="$(_pdf_ocr_strip_text_objects "${stream_file}" "${kind}")" || exit_code=$?

        # Content with a font that can also be used for normal text is left alone if there is any doubt.
        case "${kind}:${exit_code}" in
            *:0) ;;
            *:4 | invisible:3 | invisible:5) continue ;;
            *)
                _log_error "The OCR text layer of '${input_file}' has an unexpected format and can not be removed safely"
                return 1
                ;;
        esac

        printf '%b' "${escaped}" | base64 | tr -d '\n' > "${stream_file}.base64" || return 1
        jq --arg key "obj:${reference}" --rawfile data "${stream_file}.base64" \
            '{ ($key): { stream: { dict: (.qpdf[1][$key].stream.dict | del(.["/Filter"], .["/DecodeParms"], .["/Length"])), data: $data } } }' \
            "${structure_file}" >> "${objects_file}" || return 1

        PDF_OCR_REMOVED=$(( PDF_OCR_REMOVED + 1 ))
    done <<< "${references}"

    (( PDF_OCR_REMOVED > 0 )) || return 0

    jq -s --slurpfile structure "${structure_file}" '{ qpdf: [ $structure[0].qpdf[0], add ] }' "${objects_file}" \
        > "${update_file}" || return 1

    _qpdf_run "${input_file}" "${output_file}" "--update-from-json=${update_file}" || {
        _log_error "Failed to remove the OCR text layer of '${input_file}'"
        return 1
    }
}
