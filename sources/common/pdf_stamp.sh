#######################################################################################################################
# Prints the visible area and the rotation of every page of a PDF file, one line per page:
#
#   <left> <bottom> <right> <top> <rotation>
#
# The visible area is the crop box of the page, or the media box if there is no crop box (both can be inherited from
# the page tree). The rotation is 0, 90, 180 or 270 (clockwise).
#
# Usage:
#   _pdf_get_page_geometry "input.pdf"
#
# Arguments:
#   $1: Input file
# Outputs:
#   The geometry of every page
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_get_page_geometry()
{
    local -r input_file="${1}"

    _assert_is_file "${input_file}" || return $?

    _qpdf_json "${input_file}" --json-key=pages --json-key=qpdf | jq -r '
        .qpdf[1] as $objects
        | def dereference($reference): $objects["obj:" + $reference].value;
          def attribute($node; $key):
              if ($node | type) != "object" then null
              elif $node[$key] != null then $node[$key]
              elif $node["/Parent"] == null then null
              else attribute(dereference($node["/Parent"]); $key)
              end;
          .pages[]
        | dereference(.object) as $page
        | (attribute($page; "/CropBox") // attribute($page; "/MediaBox") // [0, 0, 612, 792]) as $box
        | ((attribute($page; "/Rotate") // 0) / 90 | floor * 90 | . % 360 | (. + 360) % 360) as $rotation
        | [
            ([$box[0], $box[2]] | min), ([$box[1], $box[3]] | min),
            ([$box[0], $box[2]] | max), ([$box[1], $box[3]] | max),
            $rotation
          ]
        | map(tostring) | join(" ")
    ' || {
        _log_error "Unable to determine the page sizes of '${input_file}'"
        return 1
    }
}

#######################################################################################################################
# Creates a PDF with a text stamp on every page: one page for every line of the page geometry, which is read from
# STDIN (see _pdf_get_page_geometry). The pages have the same visible area and rotation as the pages of the stamped
# document, so the stamp is laid onto a page with "qpdf --overlay" without any scaling.
#
# The text is real PDF text in one of the standard fonts (see font.sh).
#
# Usage:
#   _pdf_get_page_geometry "in.pdf" | _pdf_create_stamp "stamp.pdf" "Helvetica-Bold" 22 "#DC143C" topright 40 yes "Paid"
#
# Arguments:
#   $1: Output file
#   $2: Font name (see FONT_NAMES)
#   $3: Font size in points
#   $4: Color as #RRGGBB
#   $5: Position: topleft, topright, bottomleft, bottomright or center
#   $6: Distance to the edges in points
#   $7: Shadow: yes or no
#   $8: Text (UTF-8)
#   STDIN: Page geometry
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_create_stamp()
{
    local -r output_file="${1}"
    local -r font="${2}"
    local -r size="${3}"
    local -r color="${4}"
    local -r position="${5}"
    local -r margin="${6}"
    local -r shadow="${7}"
    local -r text="${8}"

    _font_assert_valid "${font}" || return 1

    local encoded_text
    encoded_text="$(_font_encode_text "${text}")" || return 1

    local text_width
    text_width="$(_font_get_text_width "${font}" "${encoded_text}")" || return 1

    local cap_height
    cap_height="$(_font_get_cap_height "${font}")" || return 1

    # the escaped text is passed in the environment, because awk would interpret backslashes in "-v" values
    local escaped_text
    escaped_text="$(_font_escape_pdf_string "${encoded_text}")"

    local -r red="$(( 16#${color:1:2} ))"
    local -r green="$(( 16#${color:3:2} ))"
    local -r blue="$(( 16#${color:5:2} ))"

    PDFMT_STAMP_TEXT="${escaped_text}" LC_ALL=C awk \
        -v font="${font}" -v size="${size}" -v red="${red}" -v green="${green}" -v blue="${blue}" \
        -v position="${position}" -v margin="${margin}" -v shadow="${shadow}" \
        -v text_width="${text_width}" -v cap_height="${cap_height}" '
        function emit(string)
        {
            printf "%s", string
            offset += length(string)
        }

        # number with up to three decimal places and without trailing zeros
        function number(value,    text)
        {
            text = sprintf("%.3f", value)
            sub(/\.?0+$/, "", text)
            if (text == "" || text == "-") text = "0"
            return text
        }

        {
            pages++
            left[pages] = $1
            bottom[pages] = $2
            right[pages] = $3
            top[pages] = $4
            rotation[pages] = $5
        }

        END {
            text = ENVIRON["PDFMT_STAMP_TEXT"]
            width_pt = text_width * size / 1000
            cap_pt = cap_height * size / 1000

            emit("%PDF-1.4\n")

            objects[1] = offset
            emit("1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n")

            kids = ""
            for (i = 1; i <= pages; i++) {
                kids = kids (4 + 2 * (i - 1)) " 0 R "
            }
            objects[2] = offset
            emit("2 0 obj\n<< /Type /Pages /Kids [ " kids "] /Count " pages " >>\nendobj\n")

            objects[3] = offset
            emit("3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /" font " /Encoding /WinAnsiEncoding >>\nendobj\n")

            for (i = 1; i <= pages; i++) {
                w = right[i] - left[i]
                h = top[i] - bottom[i]
                r = rotation[i]

                # size of the visible page (a page rotated by 90 or 270 degrees is shown on its side)
                if (r == 90 || r == 270) { visible_w = h; visible_h = w } else { visible_w = w; visible_h = h }

                if (position ~ /left/) x = margin
                else if (position ~ /right/) x = visible_w - margin - width_pt
                else x = (visible_w - width_pt) / 2

                if (position ~ /top/) y = visible_h - margin - cap_pt
                else if (position ~ /bottom/) y = margin
                else y = (visible_h - cap_pt) / 2

                # transformation from the visible (rotated) page to the coordinates of the page
                if (r == 90) matrix = "0 1 -1 0 " number(left[i] + w) " " number(bottom[i])
                else if (r == 180) matrix = "-1 0 0 -1 " number(left[i] + w) " " number(bottom[i] + h)
                else if (r == 270) matrix = "0 -1 1 0 " number(left[i]) " " number(bottom[i] + h)
                else matrix = "1 0 0 1 " number(left[i]) " " number(bottom[i])

                stream = "q " matrix " cm\n"
                if (shadow == "yes") {
                    stream = stream "BT /F1 " size " Tf 0.267 0.267 0.267 rg " number(x + 0.5) " " number(y - 0.5) " Td (" text ") Tj ET\n"
                }
                stream = stream "BT /F1 " size " Tf " number(red / 255) " " number(green / 255) " " number(blue / 255) " rg " number(x) " " number(y) " Td (" text ") Tj ET\n"
                stream = stream "Q\n"

                page_id = 4 + 2 * (i - 1)
                content_id = page_id + 1

                objects[page_id] = offset
                emit(page_id " 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [ " number(left[i]) " " number(bottom[i]) " " number(right[i]) " " number(top[i]) " ]")
                if (r != 0) emit(" /Rotate " r)
                emit(" /Contents " content_id " 0 R /Resources << /Font << /F1 3 0 R >> >> >>\nendobj\n")

                objects[content_id] = offset
                emit(content_id " 0 obj\n<< /Length " length(stream) " >>\nstream\n" stream "endstream\nendobj\n")
            }

            count = 4 + 2 * pages
            xref = offset
            emit("xref\n0 " count "\n0000000000 65535 f \n")
            for (i = 1; i < count; i++) {
                emit(sprintf("%010d 00000 n \n", objects[i]))
            }
            emit("trailer\n<< /Size " count " /Root 1 0 R >>\nstartxref\n" xref "\n%%EOF\n")
        }
    ' > "${output_file}"
}
