#!/usr/bin/env bash

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function set_up()
{
    export TEST_DIR="/tmp/bashunit_test_$$"
    mkdir -p "${TEST_DIR}"

    # a red RGB image and a gray image
    _imagemagick_convert -size 120x160 xc:red -quality 90 "${TEST_DIR}/red.jpg"
    _imagemagick_convert -size 160x120 xc:gray50 -colorspace Gray -quality 90 "${TEST_DIR}/gray.jpg"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function tear_down()
{
    rm -rf -- "${TEST_DIR}"
}

# Prints "<width> <height> <color space> <filter>" of the images of every page of a PDF, one line per page
function embedded_images()
{
    qpdf --json=2 --json-key=pages "${1}" | jq -r '.pages[].images[] | "\(.width) \(.height) \(.colorspace) \(.filter[0])"'
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_mm_to_points()
{
    assert_same "595.276" "$(_pdf_mm_to_points 210)"
    assert_same "841.89" "$(_pdf_mm_to_points 297)"
    assert_same "419.528" "$(_pdf_mm_to_points 148)"
    assert_same "72" "$(_pdf_mm_to_points 25.4)"
    assert_same "0" "$(_pdf_mm_to_points 0)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images()
{
    local exit_code=0
    local -r pdf="${TEST_DIR}/out.pdf"

    _pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.jpg" "${TEST_DIR}/gray.jpg" || exit_code=$?
    assert_same "0" "${exit_code}"

    # a valid PDF that qpdf does not have to repair
    exit_code=0
    qpdf --check "${pdf}" >/dev/null 2>&1 || exit_code=$?
    assert_same "0" "${exit_code}"
    assert_same "" "$(qpdf --check "${pdf}" 2>&1 | grep -i "warning" || true)"

    # one page per image, in the size of the paper format (A4)
    assert_same "2" "$(_pdf_get_num_pages "${pdf}")"
    assert_same "0 0 595.276 841.89 0"$'\n'"0 0 595.276 841.89 0" "$(_pdf_get_page_geometry "${pdf}")"
    assert_contains "(A4)" "$(pdfinfo "${pdf}" | grep -a "Page size")"

    # the images are embedded as JPEG with their color space
    assert_same "120 160 /DeviceRGB /DCTDecode"$'\n'"160 120 /DeviceGray /DCTDecode" "$(embedded_images "${pdf}")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_embeds_the_jpeg_unchanged()
{
    local -r pdf="${TEST_DIR}/out.pdf"

    _pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.jpg" "${TEST_DIR}/gray.jpg"

    # the images are objects 5 and 8 (per page: page, content, image); the raw stream is the original file
    qpdf --show-object=5 --raw-stream-data "${pdf}" > "${TEST_DIR}/object5.jpg"
    qpdf --show-object=8 --raw-stream-data "${pdf}" > "${TEST_DIR}/object8.jpg"

    assert_same "$(cksum < "${TEST_DIR}/red.jpg")" "$(cksum < "${TEST_DIR}/object5.jpg")"
    assert_same "$(cksum < "${TEST_DIR}/gray.jpg")" "$(cksum < "${TEST_DIR}/object8.jpg")"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_xref_offsets()
{
    local -r pdf="${TEST_DIR}/out.pdf"

    _pdf_create_from_images "${pdf}" 148 210 "${TEST_DIR}/red.jpg" "${TEST_DIR}/gray.jpg" "${TEST_DIR}/red.jpg"

    # every offset of the cross reference table points to its object
    local -a offsets=()
    # (LC_ALL=C: the file contains binary data of the images, which awk can not read as characters of an UTF-8 locale)
    mapfile -t offsets < <(LC_ALL=C awk '/^xref/ {table=1; next} table && $3 == "n" {print $1+0}' "${pdf}")
    assert_same "11" "${#offsets[@]}"

    local number=1
    local offset
    for offset in "${offsets[@]}"; do
        assert_same "${number} 0 obj" "$(tail -c +$(( offset + 1 )) "${pdf}" | head -n 1 | tr -d '\r')" "object ${number}"
        number=$(( number + 1 ))
    done

    assert_same "xref" "$(tail -c +$(( $(grep -a -A1 '^startxref' "${pdf}" | tail -n 1) + 1 )) "${pdf}" | head -n 1)"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_many_pages()
{
    local -r pdf="${TEST_DIR}/out.pdf"
    local -a images=()
    local _
    for _ in $(seq 1 12); do images+=("${TEST_DIR}/red.jpg"); done

    _pdf_create_from_images "${pdf}" 210 297 "${images[@]}"

    assert_same "12" "$(_pdf_get_num_pages "${pdf}")"
    assert_same "0" "$(qpdf --check "${pdf}" >/dev/null 2>&1; echo $?)"
    assert_same "12" "$(embedded_images "${pdf}" | wc -l | tr -d ' ')"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_the_images_fill_the_pages()
{
    if ! command -v gs >/dev/null 2>&1; then
        bashunit::skip "Ghostscript is required to render the pages"
        return
    fi

    local -r pdf="${TEST_DIR}/out.pdf"
    _pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.jpg" "${TEST_DIR}/gray.jpg"

    # page 1: red all over (the page is not larger than the image), page 2: gray
    gs -q -dNOPAUSE -dBATCH -sDEVICE=png16m -r20 -dFirstPage=1 -dLastPage=1 -sOutputFile="${TEST_DIR}/page1.png" "${pdf}"
    gs -q -dNOPAUSE -dBATCH -sDEVICE=png16m -r20 -dFirstPage=2 -dLastPage=2 -sOutputFile="${TEST_DIR}/page2.png" "${pdf}"

    local red
    red="$(_imagemagick_convert "${TEST_DIR}/page1.png" -format '%[fx:int(mean.r*100)] %[fx:int(mean.g*100)] %[fx:int(mean.b*100)]' info:)"
    assert_same "99 0 0" "${red}"

    local gray
    gray="$(_imagemagick_convert "${TEST_DIR}/page2.png" -format '%[fx:int(mean.r*10)] %[fx:int(mean.g*10)] %[fx:int(mean.b*10)]' info:)"
    assert_same "4 4 4" "${gray}"
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_failures()
{
    local exit_code
    local output
    local -r pdf="${TEST_DIR}/out.pdf"

    # no images
    exit_code=0
    output="$(_pdf_create_from_images "${pdf}" 210 297 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_same "ERROR: No images to create a PDF from" "${output}"

    # an image that does not exist
    exit_code=0
    output="$(_pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.jpg" "${TEST_DIR}/unknown.jpg" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "File does not exist" "${output}"

    # a PNG instead of a JPEG
    _imagemagick_convert -size 10x10 xc:red "${TEST_DIR}/red.png"
    exit_code=0
    output="$(_pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.png" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "The image is not a JPEG file" "${output}"

    # a JPEG that is damaged
    printf '\xff\xd8\xff garbage' > "${TEST_DIR}/damaged.jpg"
    exit_code=0
    output="$(_pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/damaged.jpg" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "Unable to read the image" "${output}"

    # a color space that is not supported (CMYK)
    _imagemagick_convert "${TEST_DIR}/red.jpg" -colorspace CMYK "${TEST_DIR}/cmyk.jpg"
    exit_code=0
    output="$(_pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/cmyk.jpg" 2>&1)" || exit_code=$?
    assert_same "1" "${exit_code}"
    assert_contains "is not supported (RGB or gray)" "${output}"

    # nothing is written if an image can not be used
    assert_file_not_exists "${pdf}"
}

# Prints a locale with a decimal comma (e.g. German), if one is installed
function locale_with_decimal_comma()
{
    local candidate
    for candidate in de_DE.UTF-8 de_DE.utf8 fr_FR.UTF-8 fr_FR.utf8; do
        if [[ "$(LC_ALL="${candidate}" awk 'BEGIN { printf "%.1f", 1.5 }' 2>/dev/null)" == "1,5" ]]; then
            echo "${candidate}"
            return 0
        fi
    done

    return 1
}

# /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function test_pdf_create_from_images_ignores_the_locale()
{
    local locale
    if ! locale="$(locale_with_decimal_comma)"; then
        bashunit::skip "No locale with a decimal comma is installed"
        return
    fi

    local -r pdf="${TEST_DIR}/out.pdf"

    # with a German locale awk prints decimal commas ("595,276"), which is no number in a PDF
    assert_same "595.276" "$(LC_ALL="${locale}" _pdf_mm_to_points 210)"
    assert_same "841.89" "$(LC_ALL="${locale}" _pdf_mm_to_points 297)"

    LC_ALL="${locale}" _pdf_create_from_images "${pdf}" 210 297 "${TEST_DIR}/red.jpg" "${TEST_DIR}/gray.jpg"

    assert_same "" "$(grep -a "MediaBox" "${pdf}" | grep -a -c "," | grep -v "^0$" || true)"
    assert_same "0" "$(qpdf --check "${pdf}" >/dev/null 2>&1; echo $?)"
    assert_same "0 0 595.276 841.89 0"$'\n'"0 0 595.276 841.89 0" "$(_pdf_get_page_geometry "${pdf}")"
}
