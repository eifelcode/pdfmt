#!/usr/bin/env bash
# shellcheck disable=SC2034     # the globals are used by the functions of the sources

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    TEST_DIR="$(mktemp -d)"
    cd "${TEST_DIR}" || exit 1

    PDF_WORK_DIR=""
    FILES_TO_CLEANUP=()
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    [[ -z "${PDF_WORK_DIR}" ]] || rm -rf -- "${PDF_WORK_DIR}"
    PDF_WORK_DIR=""
    FILES_TO_CLEANUP=()
    rm -rf -- "${TEST_DIR}"
}

# Strips the text objects of the given content and prints the remaining content on one line
function strip_content()
{
    printf '%b' "$1" > content
    local escaped
    escaped="$(_pdf_ocr_strip_text_objects content "${2:-}")" || return $?
    printf '%b' "${escaped}" | tr -s '[:space:]' ' '
}

# A scan with OCR text layer, created by OCRmyPDF. $1: output file, other arguments: options of OCRmyPDF
function create_ocr_pdf()
{
    local -r file="$1"; shift
    ocrmypdf -q "$@" "${ROOT_DIR}/tests/_data/no-ocr.pdf" "${file}"
}

function text_of()
{
    pdftotext -enc UTF-8 "$1" - | tr -d '[:space:]'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_strip_text_objects()
{
    assert_same "q Q /Im0 Do" "$(strip_content 'q BT 3 Tr <0041> Tj ET Q /Im0 Do')"
    assert_same "a b c" "$(strip_content 'a\nBT\n3 Tr\n(x)Tj\nET\nb\nBT (y)Tj ET\nc')"

    # operators inside of strings, hex strings and comments are no operators
    assert_same "a b" "$(strip_content 'a BT (ET \\) ET (nested ET)) Tj ET b')"
    assert_same "(BT) b" "$(strip_content '(BT) BT <45> Tj ET b')"
    assert_same "% BT b" "$(strip_content '% BT\nBT (x)Tj ET b')"

    # names that contain the letters of an operator
    assert_same "/BT gs ABT" "$(strip_content '/BT gs BT (x)Tj ET ABT')"

    # binary data in strings
    assert_same "a b" "$(strip_content 'a BT (\0000\0377\0000A)Tj ET b')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_strip_text_objects_exit_codes()
{
    local exit_code=0
    strip_content 'q /Im0 Do Q' > /dev/null || exit_code=$?
    assert_same "4" "${exit_code}"

    exit_code=0
    strip_content 'BT (x)Tj ET BI /W 1 ID x EI' > /dev/null || exit_code=$?
    assert_same "3" "${exit_code}"

    exit_code=0
    strip_content 'q BT (x)Tj' > /dev/null || exit_code=$?
    assert_same "3" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_strip_text_objects_only_invisible()
{
    assert_same "q Q /Im0 Do" "$(strip_content 'q BT 3 Tr (x) Tj [(y)] TJ (z) \047 1 2 (w) " ET Q /Im0 Do' invisible)"
    assert_same "a b c" "$(strip_content 'a BT 3 Tr (x)Tj ET b BT (y)Tj ET c' invisible)"
    assert_same "a q Q b" "$(strip_content 'a BT 3 Tr ET q Q BT (x)Tj ET b' invisible)"

    local content exit_code
    for content in \
        'BT (x) Tj ET' \
        'BT 0 Tr (x) Tj ET' \
        'BT 3 Tr (x) Tj 0 Tr (y) Tj ET' \
        'BT 3 Tr (x) Tj ET BT 2 Tr [(y)] TJ ET' \
        'q BT 3 Tr ET Q BT (x) Tj ET' \
        'BT 3 Tr ET BT 13 Tr (x) Tj ET' \
        'BT (x) \047 ET' \
        'BT 1 2 (x) " ET'; do
        exit_code=0
        strip_content "${content}" invisible > /dev/null || exit_code=$?
        assert_same "5" "${exit_code}" "${content}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_streams()
{
    cat > structure.json <<'JSON'
{ "qpdf": [ {}, {
  "obj:1 0 R": { "value": { "/Type": "/Page", "/Contents": "10 0 R", "/Resources": { "/Font": { "/F1": "20 0 R" } } } },
  "obj:2 0 R": { "value": { "/Type": "/Page", "/Contents": "11 0 R", "/Resources": { "/Font": { "/F1": "21 0 R" } } } },
  "obj:3 0 R": { "value": { "/Type": "/Page", "/Contents": "12 0 R", "/Resources": { "/Font": { "/F1": "20 0 R", "/F2": "21 0 R" } } } },
  "obj:4 0 R": { "value": { "/Type": "/Page", "/Contents": "13 0 R", "/Resources": "5 0 R" } },
  "obj:5 0 R": { "value": { "/XObject": { "/OCR": "30 0 R", "/Im0": "31 0 R" } } },
  "obj:6 0 R": { "value": { "/Type": "/Page", "/Contents": "14 0 R", "/Resources": {} } },
  "obj:7 0 R": { "value": { "/Type": "/Page", "/Contents": "40 0 R", "/Resources": { "/Font": { "/F1": "22 0 R" } } } },
  "obj:8 0 R": { "value": { "/Type": "/Page", "/Contents": "15 0 R", "/Resources": { "/Font": { "/F1": "23 0 R", "/F2": "24 0 R" } } } },
  "obj:9 0 R": { "value": { "/Type": "/Page", "/Contents": "16 0 R", "/Resources": { "/Font": { "/F1": "23 0 R", "/F2": "21 0 R" } } } },
  "obj:23 0 R": { "value": { "/BaseFont": "/MPDFAA+NotoSans" } },
  "obj:24 0 R": { "value": { "/BaseFont": "/MPDFAB+Occulta" } },
  "obj:20 0 R": { "value": { "/BaseFont": "/GlyphLessFont" } },
  "obj:21 0 R": { "value": { "/BaseFont": "/Helvetica" } },
  "obj:22 0 R": { "value": { "/BaseFont": "/SRXIVW+GlyphLessFont" } },
  "obj:30 0 R": { "stream": { "dict": { "/Subtype": "/Form", "/Resources": { "/Font": { "/f": "20 0 R" } } } } },
  "obj:31 0 R": { "stream": { "dict": { "/Subtype": "/Image" } } },
  "obj:40 0 R": { "value": [ "41 0 R", "42 0 R" ] }
} ] }
JSON

    # page 1: only GlyphLessFont / 2: other font / 3: both fonts / 4: GlyphLessFont in a form / 6: no font /
    # 7: subset of GlyphLessFont, the contents are an indirect array / 8: the fonts of OCRmyPDF 17 /
    # 9: a font of OCRmyPDF 17 and another font
    local -r expected=$'10 0 R\n13 0 R\n15 0 R invisible\n30 0 R\n41 0 R\n42 0 R'
    assert_same "${expected}" "$(_pdf_ocr_streams structure.json)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove()
{
    create_ocr_pdf ocr.pdf --output-type pdf
    assert_same "PDFwithnoOCR" "$(text_of ocr.pdf)"

    _pdf_ocr_remove ocr.pdf out.pdf

    assert_greater_than "0" "${PDF_OCR_REMOVED}"
    assert_same "" "$(text_of out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_from_pdfa()
{
    # the default of OCRmyPDF: Ghostscript writes the text into the content of the page
    create_ocr_pdf ocr.pdf
    assert_same "PDFwithnoOCR" "$(text_of ocr.pdf)"

    _pdf_ocr_remove ocr.pdf out.pdf

    assert_greater_than "0" "${PDF_OCR_REMOVED}"
    assert_same "" "$(text_of out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_does_not_change_the_pages()
{
    create_ocr_pdf ocr.pdf
    _pdf_ocr_remove ocr.pdf out.pdf

    local file
    for file in ocr out; do
        gs -q -dSAFER -dBATCH -dNOPAUSE -sDEVICE=pnggray -r50 -o "${file}.png" "${file}.pdf"
    done

    local exit_code=0
    cmp -s ocr.png out.png || exit_code=$?
    assert_same "0" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_keeps_other_text()
{
    create_ocr_pdf ocr.pdf
    qpdf --empty --pages "${ROOT_DIR}/tests/_data/pages.pdf" 1 ocr.pdf -- mixed.pdf
    local -r digital_text="$(text_of "${ROOT_DIR}/tests/_data/pages.pdf" | head -c 1)"

    _pdf_ocr_remove mixed.pdf out.pdf

    assert_same "2" "$(qpdf --show-npages out.pdf)"
    assert_not_contains "PDFwithnoOCR" "$(text_of out.pdf)"
    assert_contains "${digital_text}" "$(text_of out.pdf)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_fonts_of_ocrmypdf_17()
{
    # Independent of the installed version of OCRmyPDF: a page with NotoSans, once with invisible and once with visible
    # text
    local mode content
    for mode in 3 0; do
        rm -f in.pdf out.pdf
        content="$(printf 'BT %s Tr /F1 24 Tf 100 100 Td (Scanned) Tj ET' "${mode}" | base64 | tr -d '\n')"
        jq -n --arg content "${content}" '{ qpdf: [
            { jsonversion: 2, pdfversion: "1.7", pushedinheritedpageresources: false, calledgetallpages: false, maxobjectid: 5 },
            {
                "obj:1 0 R": { value: { "/Type": "/Catalog", "/Pages": "2 0 R" } },
                "obj:2 0 R": { value: { "/Type": "/Pages", "/Count": 1, "/Kids": [ "3 0 R" ] } },
                "obj:3 0 R": { value: {
                    "/Type": "/Page", "/Parent": "2 0 R", "/MediaBox": [ 0, 0, 595, 842 ], "/Contents": "4 0 R",
                    "/Resources": { "/Font": { "/F1": "5 0 R" } } } },
                "obj:4 0 R": { stream: { dict: {}, data: $content } },
                "obj:5 0 R": { value: { "/Type": "/Font", "/Subtype": "/Type1", "/BaseFont": "/MPDFAA+NotoSans" } },
                trailer: { value: { "/Root": "1 0 R" } }
            } ] }' > in.json
        qpdf --json-input in.json in.pdf

        _pdf_ocr_remove in.pdf out.pdf

        if [[ "${mode}" == 3 ]]; then
            assert_same "1" "${PDF_OCR_REMOVED}"
            assert_not_contains "Tj" "$(qpdf --qdf --object-streams=disable out.pdf - | LC_ALL=C tr -cd '[:print:]')"
        else
            assert_same "0" "${PDF_OCR_REMOVED}"
            assert_file_not_exists out.pdf
        fi
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_nothing_to_remove()
{
    local file
    for file in pages.pdf no-ocr.pdf; do
        _pdf_ocr_remove "${ROOT_DIR}/tests/_data/${file}" out.pdf

        assert_same "0" "${PDF_OCR_REMOVED}" "${file}"
        assert_file_not_exists out.pdf
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_unexpected_content()
{
    # a stream of a page with GlyphLessFont, independent of the font that the installed OCRmyPDF uses
    function _pdf_ocr_streams()
    {
        jq -r 'first(.qpdf[1][] | .value? | objects | select(.["/Type"] == "/Page") | .["/Contents"]
            | if type == "array" then .[0] else . end)' "$1"
    }
    function _pdf_ocr_strip_text_objects() { return 3; }

    local exit_code=0 output
    output="$(_pdf_ocr_remove "${ROOT_DIR}/tests/_data/no-ocr.pdf" out.pdf 2>&1)" || exit_code=$?

    assert_same "1" "${exit_code}"
    assert_contains "can not be removed safely" "${output}"
    assert_file_not_exists out.pdf
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_files_for_qpdf_have_an_extension_that_apparmor_allows()
{
    # see test_pdf_files_for_qpdf_have_an_extension_that_apparmor_allows in pdf_protection_test.sh
    create_ocr_pdf ocr.pdf --output-type pdf

    function qpdf()
    {
        local argument
        for argument in "$@"; do
            case "${argument}" in
                --update-from-json=*) echo "${argument#*=}" ;;
            esac
        done >> "${TEST_DIR}/qpdf.files"

        command qpdf "$@"
    }

    _pdf_ocr_remove ocr.pdf out.pdf
    unset -f qpdf

    assert_matches '\.json$' "$(cat qpdf.files)"
}

# Adds three annotations to the first page: a free text that draws its text itself (with BT ... ET, like the OCR text
# layer), a highlight and a link. $1: input file, $2: output file
function add_annotations()
{
    qpdf --json=2 --json-key=qpdf "$1" > annotate-structure.json

    local -r appearance="$(printf 'BT /F1 24 Tf 5 15 Td (Approved) Tj ET' | base64 | tr -d '\n')"
    jq --arg appearance "${appearance}" '.qpdf as [$head, $objects]
        | ([ $objects | to_entries[] | select((.value.value? | objects | .["/Type"]) == "/Page") ][0]) as $page
        | { qpdf: [ $head, {
            ($page.key): { value: ($page.value.value + { "/Annots": [ "9001 0 R", "9003 0 R", "9004 0 R" ] }) },
            "obj:9001 0 R": { value: {
                "/Type": "/Annot", "/Subtype": "/FreeText", "/Rect": [ 100, 100, 300, 150 ],
                "/Contents": "u:Approved", "/DA": "u:/F1 24 Tf", "/AP": { "/N": "9002 0 R" } } },
            "obj:9002 0 R": { stream: {
                dict: {
                    "/Type": "/XObject", "/Subtype": "/Form", "/BBox": [ 0, 0, 200, 50 ],
                    "/Resources": { "/Font": { "/F1": { "/Type": "/Font", "/Subtype": "/Type1", "/BaseFont": "/Helvetica" } } } },
                data: $appearance } },
            "obj:9003 0 R": { value: {
                "/Type": "/Annot", "/Subtype": "/Highlight", "/Rect": [ 100, 200, 300, 230 ],
                "/QuadPoints": [ 100, 230, 300, 230, 100, 200, 300, 200 ], "/Contents": "u:Check this" } },
            "obj:9004 0 R": { value: {
                "/Type": "/Annot", "/Subtype": "/Link", "/Rect": [ 100, 300, 300, 330 ],
                "/A": { "/S": "/URI", "/URI": "u:https://www.eifelcode.com" } } }
          } ] }' annotate-structure.json > annotate-update.json

    qpdf "$1" "$2" --update-from-json=annotate-update.json
}

# Prints the annotations of a PDF file, including the content of their appearances
function annotations_of()
{
    qpdf --json=2 --json-key=qpdf --json-stream-data=inline --decode-level=generalized "$1" | jq -S '.qpdf[1] as $objects
        | def resolve:
            if type == "string" and test("^[0-9]+ [0-9]+ R$") then
                $objects["obj:" + .] | if has("stream") then .stream.data else .value end
            else . end;
          [ $objects[] | .value? | objects | select(.["/Type"] == "/Page")
            | .["/Annots"] // [] | resolve | .[] | resolve
            | if has("/AP") then .["/AP"]["/N"] |= resolve else . end ]'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_remove_keeps_annotations()
{
    # both places where OCRmyPDF can store the text: a form (pdf) and the content of the page (pdfa)
    local type
    for type in pdf pdfa; do
        rm -f ocr.pdf annotated.pdf out.pdf
        create_ocr_pdf ocr.pdf --output-type "${type}"
        add_annotations ocr.pdf annotated.pdf

        local before
        before="$(annotations_of annotated.pdf)"
        assert_same "3" "$(jq length <<< "${before}")" "${type}"

        _pdf_ocr_remove annotated.pdf out.pdf

        assert_greater_than "0" "${PDF_OCR_REMOVED}" "${type}"
        assert_not_contains "PDFwithnoOCR" "$(text_of out.pdf)"
        assert_same "${before}" "$(annotations_of out.pdf)" "${type}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_page_text()
{
    # shellcheck disable=SC1091     # ROOT_DIR is provided by the bootstrap.
    source "$ROOT_DIR/tests/_helpers/pdf.sh"
    local -r pages="${ROOT_DIR}/tests/_data/pages.pdf"

    # without annotations: the text of the file
    assert_same "$(pdftotext -enc UTF-8 "${pages}" -)" "$(_pdf_ocr_page_text "${pages}")"

    # the text of an annotation is left out, the text of the page not
    add_free_text_annotation "${pages}" text.pdf "Approved"
    assert_contains "Approved" "$(pdftotext text.pdf -)"
    assert_same "$(pdftotext -enc UTF-8 "${pages}" -)" "$(_pdf_ocr_page_text text.pdf)"

    add_free_text_annotation "${ROOT_DIR}/tests/_data/no-ocr.pdf" scan.pdf "Approved"
    assert_same "" "$(_pdf_ocr_page_text scan.pdf | tr -d '[:space:]')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_ocr_has_annotations()
{
    local file exit_code
    for file in annotations.pdf:0 pages.pdf:1 no-ocr.pdf:1 unknown-file.pdf:0; do
        exit_code=0
        _pdf_ocr_has_annotations "${ROOT_DIR}/tests/_data/${file%:*}" || exit_code=$?
        assert_same "${file#*:}" "${exit_code}" "${file%:*}"
    done
}
