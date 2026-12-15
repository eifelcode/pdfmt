#######################################################################################################################
# Converts a length in millimeters to PDF points (1 point = 1/72 inch) with up to three decimal places.
#
# Usage:
#   _pdf_mm_to_points 210     # 595.276
#
# Arguments:
#   $1: Length in millimeters
# Outputs:
#   The length in points
#######################################################################################################################
function _pdf_mm_to_points()
{
    # (LC_ALL=C: with a German locale awk would print a decimal comma, which is no number in a PDF)
    LC_ALL=C awk -v mm="${1}" 'BEGIN {
        text = sprintf("%.3f", mm * 72 / 25.4)
        sub(/\.?0+$/, "", text)
        print text
    }'
}

#######################################################################################################################
# Creates a PDF from JPEG images: one page for every image, each image fills its page. The JPEG data is embedded as it
# is (no new compression, no ImageMagick involved: its security policy forbids PDF files on many systems).
#
# Only RGB and gray JPEGs are supported (what scanners produce).
#
# Usage:
#   _pdf_create_from_images "out.pdf" 210 297 "page1.jpg" "page2.jpg"
#
# Arguments:
#   $1: Output file
#   $2: Width of the pages in millimeters
#   $3: Height of the pages in millimeters
#   $@: JPEG files
# Outputs:
#   Outputs a message to STDERR if an image can not be used
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_create_from_images()
{
    local -r output_file="${1}"
    local -r width="$(_pdf_mm_to_points "${2}")"
    local -r height="$(_pdf_mm_to_points "${3}")"
    shift 3

    if (( $# == 0 )); then
        _log_error "No images to create a PDF from"
        return 1
    fi

    # Check all images before the PDF is written: size and color space (as ImageMagick reads them)
    local -a color_spaces=()
    local image
    local info
    local pixels_wide pixels_high color_space
    local -a image_sizes=()
    for image in "$@"; do
        _assert_is_file "${image}" || return 1

        if [[ "$(head -c 2 "${image}" | od -An -tx1 | tr -d ' \n')" != "ffd8" ]]; then
            _log_error "The image is not a JPEG file: ${image}"
            return 1
        fi

        info="$(_imagemagick_convert "${image}" -format '%w %h %[colorspace]' info: 2>/dev/null)" || {
            _log_error "Unable to read the image: ${image}"
            return 1
        }
        read -r pixels_wide pixels_high color_space <<< "${info}"

        case "${color_space}" in
            sRGB|RGB) color_spaces+=("DeviceRGB") ;;
            Gray)     color_spaces+=("DeviceGray") ;;
            *)
                _log_error "The color space '${color_space}' of the image is not supported (RGB or gray): ${image}"
                return 1
                ;;
        esac
        image_sizes+=("${pixels_wide} ${pixels_high}")
    done

    # The objects: 1 catalog, 2 page tree, then for every image the page, its content and the image.
    local -a offsets=()
    local -r num_pages="$#"
    local index

    # (the size of the file written so far is the offset of the next object)
    : > "${output_file}" || return 1
    printf '%%PDF-1.4\n%%\342\343\317\323\n' >> "${output_file}"

    offsets[1]="$(( $(wc -c < "${output_file}") ))"
    printf '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n' >> "${output_file}"

    local kids=""
    for (( index=0; index<num_pages; index++ )); do
        kids+="$(( 3 + 3 * index )) 0 R "
    done
    offsets[2]="$(( $(wc -c < "${output_file}") ))"
    printf '2 0 obj\n<< /Type /Pages /Kids [ %s] /Count %d >>\nendobj\n' "${kids}" "${num_pages}" >> "${output_file}"

    local page_id content_id image_id content
    local -a images=("$@")
    for (( index=0; index<num_pages; index++ )); do
        page_id="$(( 3 + 3 * index ))"
        content_id="$(( page_id + 1 ))"
        image_id="$(( page_id + 2 ))"
        read -r pixels_wide pixels_high <<< "${image_sizes[index]}"

        offsets[page_id]="$(( $(wc -c < "${output_file}") ))"
        printf '%d 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [ 0 0 %s %s ] /Contents %d 0 R /Resources << /XObject << /Im0 %d 0 R >> >> >>\nendobj\n' \
            "${page_id}" "${width}" "${height}" "${content_id}" "${image_id}" >> "${output_file}"

        content="$(printf 'q %s 0 0 %s 0 0 cm\n/Im0 Do\nQ\n' "${width}" "${height}")"
        offsets[content_id]="$(( $(wc -c < "${output_file}") ))"
        printf '%d 0 obj\n<< /Length %d >>\nstream\n%s\nendstream\nendobj\n' \
            "${content_id}" "$(( ${#content} + 1 ))" "${content}" >> "${output_file}"

        offsets[image_id]="$(( $(wc -c < "${output_file}") ))"
        {
            printf '%d 0 obj\n<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /%s /BitsPerComponent 8 /Filter /DCTDecode /Length %d >>\nstream\n' \
                "${image_id}" "${pixels_wide}" "${pixels_high}" "${color_spaces[index]}" "$(( $(wc -c < "${images[index]}") ))"
            cat "${images[index]}"
            printf '\nendstream\nendobj\n'
        } >> "${output_file}"
    done

    local -r count="$(( 3 + 3 * num_pages ))"
    local -r xref="$(( $(wc -c < "${output_file}") ))"
    printf 'xref\n0 %d\n0000000000 65535 f \n' "${count}" >> "${output_file}"
    for (( index=1; index<count; index++ )); do
        printf '%010d 00000 n \n' "${offsets[index]}" >> "${output_file}"
    done
    printf 'trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' "${count}" "${xref}" >> "${output_file}"
}
