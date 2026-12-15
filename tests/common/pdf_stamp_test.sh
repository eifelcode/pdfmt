#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_DIR}"
}

# Changes the page objects of a PDF with a jq filter on the qpdf JSON.
#   $1: input file, $2: output file, $3: jq filter, which is applied to the value of every page object
function edit_pages()
{
    local -r input="${1}"
    local -r output="${2}"
    local -r filter="${3}"

    qpdf --json=2 "${input}" > "${TEST_DIR}/edit.json"
    jq "reduce (.qpdf[1] | to_entries[] | select(.value.value?.\"/Type\"? == \"/Page\") | .key) as \$key (.; .qpdf[1][\$key].value |= (${filter}))" \
        "${TEST_DIR}/edit.json" > "${TEST_DIR}/edited.json"
    qpdf --update-from-json="${TEST_DIR}/edited.json" "${input}" "${output}"
}

# Prints the text lines of the content stream of the stamp: "<x> <y> Td (<text>) Tj ET"
function text_lines()
{
    grep -a " Td (" "${1}" | sed 's/^BT .* rg //'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_page_geometry()
{
    local exit_code=0
    local output

    output="$(_pdf_get_page_geometry "${ROOT_DIR}/tests/_data/duplex-frontside.pdf")" || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "0 0 595 842 0"$'\n'"0 0 595 842 0"$'\n'"0 0 595 842 0"$'\n'"0 0 595 842 0" "${output}"

    # another page size
    edit_pages "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" "${TEST_DIR}/letter.pdf" '.["/MediaBox"] = [0, 0, 612, 792]'
    assert_same "0 0 612 792 0" "$(_pdf_get_page_geometry "${TEST_DIR}/letter.pdf" | head -n 1)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_page_geometry_rotation()
{
    local -r input="${ROOT_DIR}/tests/_data/duplex-frontside.pdf"

    # rotation of single pages (qpdf rotates by +90 degrees)
    qpdf "${input}" --rotate=+90:2 --rotate=+180:3 --rotate=+270:4 -- "${TEST_DIR}/rotated.pdf"
    assert_same "0 90 180 270" "$(_pdf_get_page_geometry "${TEST_DIR}/rotated.pdf" | awk '{print $5}' | tr '\n' ' ' | sed 's/ $//')"

    # negative values and values above 360 are normalized
    edit_pages "${input}" "${TEST_DIR}/negative.pdf" '.["/Rotate"] = -90'
    assert_same "270" "$(_pdf_get_page_geometry "${TEST_DIR}/negative.pdf" | head -n 1 | awk '{print $5}')"
    edit_pages "${input}" "${TEST_DIR}/large.pdf" '.["/Rotate"] = 450'
    assert_same "90" "$(_pdf_get_page_geometry "${TEST_DIR}/large.pdf" | head -n 1 | awk '{print $5}')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_page_geometry_crop_box()
{
    # the visible area is the crop box
    edit_pages "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" "${TEST_DIR}/crop.pdf" '.["/CropBox"] = [50, 100, 450, 700]'
    assert_same "50 100 450 700 0" "$(_pdf_get_page_geometry "${TEST_DIR}/crop.pdf" | head -n 1)"

    # corners given in the other order
    edit_pages "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" "${TEST_DIR}/reversed.pdf" '.["/MediaBox"] = [595, 842, 0, 0]'
    assert_same "0 0 595 842 0" "$(_pdf_get_page_geometry "${TEST_DIR}/reversed.pdf" | head -n 1)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_page_geometry_inherited_attributes()
{
    local -r input="${ROOT_DIR}/tests/_data/duplex-frontside.pdf"

    # media box and rotation at the page tree node instead of the pages
    qpdf --json=2 "${input}" > "${TEST_DIR}/tree.json"
    jq '
        (.qpdf[1] | to_entries[] | select(.value.value?."/Type"? == "/Pages") | .key) as $tree
        | reduce (.qpdf[1] | to_entries[] | select(.value.value?."/Type"? == "/Page") | .key) as $key (.;
            .qpdf[1][$key].value |= del(."/MediaBox", ."/Rotate"))
        | .qpdf[1][$tree].value["/MediaBox"] = [0, 0, 300, 400]
        | .qpdf[1][$tree].value["/Rotate"] = 90
    ' "${TEST_DIR}/tree.json" > "${TEST_DIR}/tree_edited.json"
    qpdf --update-from-json="${TEST_DIR}/tree_edited.json" "${input}" "${TEST_DIR}/inherited.pdf"

    assert_same "0 0 300 400 90" "$(_pdf_get_page_geometry "${TEST_DIR}/inherited.pdf" | head -n 1)"
    assert_same "4" "$(_pdf_get_page_geometry "${TEST_DIR}/inherited.pdf" | wc -l | tr -d ' ')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_get_page_geometry_file_not_found()
{
    local exit_code=0

    _pdf_get_page_geometry "${TEST_DIR}/unknown.pdf" >/dev/null 2>&1 || exit_code=$?

    assert_same "1" "${exit_code}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp()
{
    local exit_code=0
    local -r stamp="${TEST_DIR}/stamp.pdf"

    qpdf "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" --rotate=+90:2 -- "${TEST_DIR}/input.pdf"
    _pdf_get_page_geometry "${TEST_DIR}/input.pdf" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40 no "Paid" || exit_code=$?
    assert_same "0" "${exit_code}"

    # a valid PDF
    exit_code=0
    qpdf --check "${stamp}" >/dev/null 2>&1 || exit_code=$?
    assert_same "0" "${exit_code}"

    # with the same pages (visible area and rotation) as the PDF to stamp
    assert_same "$(_pdf_get_page_geometry "${TEST_DIR}/input.pdf")" "$(_pdf_get_page_geometry "${stamp}")"

    # real text
    assert_same "Paid Paid Paid Paid" "$(for i in 1 2 3 4; do pdftotext -f "${i}" -l "${i}" "${stamp}" - | tr -d '[:space:]'; echo -n ' '; done | sed 's/ $//')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_positions()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"
    local -r geometry="0 0 595 842 0"

    # "Paid" in Helvetica-Bold, 22 pt: width 2112/1000*22 = 46.464 pt, cap height 0.718*22 = 15.796 pt
    echo "${geometry}" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40 no "Paid"
    assert_same "508.536 786.204 Td (Paid) Tj ET" "$(text_lines "${stamp}")"

    echo "${geometry}" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topleft 40 no "Paid"
    assert_same "40 786.204 Td (Paid) Tj ET" "$(text_lines "${stamp}")"

    echo "${geometry}" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" bottomleft 40 no "Paid"
    assert_same "40 40 Td (Paid) Tj ET" "$(text_lines "${stamp}")"

    echo "${geometry}" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" bottomright 40 no "Paid"
    assert_same "508.536 40 Td (Paid) Tj ET" "$(text_lines "${stamp}")"

    echo "${geometry}" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" center 40 no "Paid"
    assert_same "274.268 413.102 Td (Paid) Tj ET" "$(text_lines "${stamp}")"

    # the area does not have to start at the origin (crop box), the margin is relative to the area
    echo "50 100 450 700 0" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topleft 30 no "Paid"
    assert_contains "q 1 0 0 1 50 100 cm" "$(grep -a "cm$" "${stamp}")"
    assert_same "30 554.204 Td (Paid) Tj ET" "$(text_lines "${stamp}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_color_and_shadow()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"

    echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40 yes "Paid"

    # first the dark shadow (0.5 pt to the right and below), then the text
    assert_same "2" "$(grep -a -c " Td (Paid) Tj ET" "${stamp}")"
    assert_contains "0.267 0.267 0.267 rg 509.036 785.704 Td (Paid) Tj ET" "$(grep -a "0.267 0.267 0.267 rg" "${stamp}")"
    assert_contains "0.863 0.078 0.235 rg 508.536 786.204 Td (Paid) Tj ET" "$(grep -a "0.863 0.078 0.235 rg" "${stamp}")"

    echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#00ff00" topright 40 no "Paid"
    assert_same "1" "$(grep -a -c " Td (Paid) Tj ET" "${stamp}")"
    assert_contains "0 1 0 rg" "$(grep -a " Td (" "${stamp}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_rotated_pages()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"

    # the stamp has the same rotation and is placed in the visible (rotated) page
    printf '0 0 595 842 0\n0 0 595 842 90\n0 0 595 842 180\n0 0 595 842 270\n' \
        | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40 no "Paid"

    local matrices
    matrices="$(grep -a "cm$" "${stamp}" | tr '\n' ';')"
    assert_same "q 1 0 0 1 0 0 cm;q 0 1 -1 0 595 0 cm;q -1 0 0 -1 595 842 cm;q 0 -1 1 0 0 842 cm;" "${matrices}"

    # on the sides, width and height of the visible page are swapped (842 wide, 595 high)
    assert_same "508.536 786.204 Td (Paid) Tj ET;755.536 539.204 Td (Paid) Tj ET;508.536 786.204 Td (Paid) Tj ET;755.536 539.204 Td (Paid) Tj ET;" \
        "$(text_lines "${stamp}" | tr '\n' ';')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_special_characters()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"
    local -r text='Bezahlt (ok) \ Grüße 5€'

    echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" Times-Roman 18 "#000000" center 10 no "${text}"

    # ASCII only in the file, extracted text is the original text
    assert_same "0" "$(LC_ALL=C grep -a -c -E '[^[:print:][:space:]]' "${stamp}" || true)"
    assert_same "Bezahlt (ok) \\ Grüße 5€" "$(pdftotext -enc UTF-8 "${stamp}" - | tr -s '[:space:]' ' ' | sed 's/ $//')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_all_fonts()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"
    local font

    for font in "${FONT_NAMES[@]}"; do
        rm -f "${stamp}"
        echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" "${font}" 22 "#DC143C" topright 40 yes "Paid"

        assert_same "0" "$(qpdf --check "${stamp}" >/dev/null 2>&1; echo $?)" "${font}"
        assert_contains "/BaseFont /${font} " "$(grep -a "BaseFont" "${stamp}")"
        assert_same "Paid" "$(pdftotext "${stamp}" - | tr -d '[:space:]' | sed 's/PaidPaid/Paid/')" "${font}"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_failures()
{
    local exit_code=0
    local output
    local -r stamp="${TEST_DIR}/stamp.pdf"

    # unsupported font, not encodable text: error and no output file
    output="$(echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" "Arial" 22 "#DC143C" topright 40 no "Paid" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Unsupported font 'Arial'" "${output}"

    exit_code=0
    output="$(echo "0 0 595 842 0" | _pdf_create_stamp "${stamp}" Helvetica 22 "#DC143C" topright 40 no "日本語" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "not available in the fonts" "${output}"

    assert_file_not_exists "${stamp}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_is_in_the_corner_of_rotated_pages()
{
    if ! command -v gs >/dev/null 2>&1; then
        bashunit::skip "Ghostscript is required to render the pages"
        return
    fi

    local -r stamp="${TEST_DIR}/stamp.pdf"
    local -r stamped="${TEST_DIR}/stamped.pdf"

    qpdf "${ROOT_DIR}/tests/_data/duplex-frontside.pdf" --rotate=+90:2 --rotate=+180:3 --rotate=+270:4 -- "${TEST_DIR}/input.pdf"
    _pdf_get_page_geometry "${TEST_DIR}/input.pdf" | _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40 no "Paid"
    _pdf_overlay "${TEST_DIR}/input.pdf" "${stamp}" "${stamped}"

    # render with 36 dpi (half of the size in points); margin 40 pt = 20 px. The red text must be in the top right
    # corner of the displayed page, no matter how the page is rotated, and must not be scaled (46.5 pt = 23 px wide).
    local page
    local size
    local box
    for page in 1 2 3 4; do
        gs -q -dNOPAUSE -dBATCH -sDEVICE=png16m -r36 -dFirstPage="${page}" -dLastPage="${page}" \
            -sOutputFile="${TEST_DIR}/page${page}.png" "${stamped}"

        size="$(_imagemagick_convert "${TEST_DIR}/page${page}.png" -format '%w %h' info:)"
        box="$(_imagemagick_convert "${TEST_DIR}/page${page}.png" -fuzz 25% -fill white +opaque 'rgb(219,20,61)' -trim -format '%w %h %X %Y' info: | tr -d '+')"

        local width box_width box_x box_y
        read -r width _ <<< "${size}"
        read -r box_width _ box_x box_y <<< "${box}"

        # distance of the text to the right and top edge: about 20 px (+- 3 px)
        local to_right=$(( width - box_x - box_width ))
        local to_top="${box_y}"
        assert_same "1" "$(( to_right >= 17 && to_right <= 23 ))" "page ${page}: distance to the right edge is ${to_right} px"
        assert_same "1" "$(( to_top >= 17 && to_top <= 26 ))" "page ${page}: distance to the top edge is ${to_top} px"
        assert_same "1" "$(( box_width >= 21 && box_width <= 25 ))" "page ${page}: text width is ${box_width} px"
    done
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_xref_offsets()
{
    local -r stamp="${TEST_DIR}/stamp.pdf"

    # The offsets of the cross reference table are counted while the file is written (awk function "emit"). Every
    # offset has to point to its object, otherwise PDF viewers have to repair the file.
    printf '0 0 595 842 0\n0 0 200 300 90\n0 0 595 842 0\n' | _pdf_create_stamp "${stamp}" Helvetica 12 "#000000" center 10 yes "Offsets (\\) é"

    local -a offsets=()
    mapfile -t offsets < <(awk '/^xref/ {table=1; next} table && $3 == "n" {print $1+0}' "${stamp}")
    assert_same "9" "${#offsets[@]}"

    local number=1
    local offset
    for offset in "${offsets[@]}"; do
        assert_same "${number} 0 obj" "$(tail -c +$(( offset + 1 )) "${stamp}" | head -n 1)" "object ${number}"
        number=$(( number + 1 ))
    done

    # startxref points to the table, qpdf finds no problem and does not have to repair the file
    assert_same "xref" "$(tail -c +$(( $(grep -a -A1 '^startxref' "${stamp}" | tail -n 1) + 1 )) "${stamp}" | head -n 1)"
    assert_same "" "$(qpdf --check "${stamp}" 2>&1 | grep -i "warning" || true)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_stamp_ignores_the_locale()
{
    local locale=""
    local candidate
    for candidate in de_DE.UTF-8 de_DE.utf8 fr_FR.UTF-8 fr_FR.utf8; do
        if [[ "$(LC_ALL="${candidate}" awk 'BEGIN { printf "%.1f", 1.5 }' 2>/dev/null)" == "1,5" ]]; then
            locale="${candidate}"
            break
        fi
    done

    if [[ -z "${locale}" ]]; then
        bashunit::skip "No locale with a decimal comma is installed"
        return
    fi

    local -r stamp="${TEST_DIR}/stamp.pdf"

    # numbers with a decimal point also if the user has a German locale
    echo "0 0 595.276 841.89 0" | LC_ALL="${locale}" _pdf_create_stamp "${stamp}" Helvetica-Bold 22 "#DC143C" topright 40.5 yes "Paid"

    assert_same "0" "$(grep -a -c -E '[0-9],[0-9]' "${stamp}" || true)"
    assert_same "0" "$(qpdf --check "${stamp}" >/dev/null 2>&1; echo $?)"
}
