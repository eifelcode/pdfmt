#######################################################################################################################
# Determines and prints the total number of pages of a given PDF file.
#
# Usage:
#   _pdf_get_num_pages "test.pdf"
#
# Arguments:
#   $1: Input file
# Outputs:
#   - Outputs a message to STDERR if the total number of pages can not be determined
#   - The number of pages
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_get_num_pages()
{
    local -r input_file="${1}"

    _assert_is_file "${input_file}" "Unable to determine the total number of pages" || return 1

    # qpdf exits with 3 if the PDF has warnings only; the number of pages is printed anyway
    local num_pages
    num_pages="$(qpdf --show-npages "${input_file}" 2>/dev/null)" || true

    _assert_is_digit "${num_pages}" "Unable to determine the total number of pages" || return $?

    echo "$num_pages"
}

#######################################################################################################################
# Creates a new PDF from page ranges of one or more PDF files, in the given order.
#
# Usage:
#   _pdf_assemble "out.pdf" "a.pdf" "1-3,7" "b.pdf" "z-1"
#   _pdf_assemble --collate "out.pdf" "front.pdf" "1-z" "back.pdf" "z-1"
#
# Page ranges are qpdf page ranges: "1-3,7" selects pages, "z" is the last page, "z-1" reverses all pages. A page
# can be selected several times. With --collate pages of the ranges are interleaved: first page of the first range,
# first page of the second range, second page of the first range, ...
#
# Arguments:
#   $1: (optional) --collate
#   $1: Output file
#   $@: Pairs of input file and page range
# Returns:
#   0 on success, otherwise the exit code of qpdf
#######################################################################################################################
function _pdf_assemble()
{
    local -a options=()
    if [[ "${1:-}" == "--collate" ]]; then
        options+=(--collate)
        shift
    fi

    local -r output_file="${1}"
    shift

    # (the expansion of an empty array is an error with "set -u" in Bash < 4.4)
    _qpdf_run --empty ${options[@]+"${options[@]}"} --pages "$@" -- "${output_file}"
}

#######################################################################################################################
# Creates a new PDF with the given pages of a PDF file, in the given order.
#
# Usage:
#   _pdf_select_pages "in.pdf" "out.pdf" 3 1 5 6
#   _pdf_select_pages "in.pdf" "out.pdf" "1-4,8" "z"
#
# Arguments:
#   $1: Input file
#   $2: Output file
#   $@: Page numbers or qpdf page ranges
# Returns:
#   0 on success, otherwise the exit code of qpdf
#######################################################################################################################
function _pdf_select_pages()
{
    local -r input_file="${1}"
    local -r output_file="${2}"
    shift 2

    local pages
    pages="$(IFS=,; echo "$*")"

    _pdf_assemble "${output_file}" "${input_file}" "${pages}"
}

#######################################################################################################################
# Splits a PDF file into several files with a fixed number of pages (the last file may have fewer pages) in a single
# qpdf call. The files are named "<output prefix><number>.pdf" with numbers without leading zeros: 1, 2, 3, ...
#
# Existing files are not checked or protected, this is up to the caller.
#
# Usage:
#   _pdf_split_pages "in.pdf" "out_"        # one page per file: out_1.pdf, out_2.pdf, ...
#   _pdf_split_pages "in.pdf" "out_" 4      # 4 pages per file
#
# Arguments:
#   $1: Input file
#   $2: Prefix of the output files (may contain a directory)
#   $3: (optional) Number of pages per file (default: 1)
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_split_pages()
{
    local -r input_file="${1}"
    local -r output_prefix="${2}"
    local -r pages_per_file="${3:-1}"

    # qpdf names the files itself (with leading zeros and, for more than one page, the page range), therefore it
    # works in a temporary directory; the files are renamed afterwards.
    local raw_dir
    raw_dir="$(mktemp -d)" || return 1
    FILES_TO_CLEANUP+=("${raw_dir}")

    _qpdf_run "${input_file}" "--split-pages=${pages_per_file}" "${raw_dir}/part.pdf" || return $?

    # qpdf pads the numbers to the same width, so the alphabetical order is the page order
    local -a parts=()
    mapfile -t parts < <(find "${raw_dir}" -type f -name 'part*.pdf' | LC_ALL=C sort)
    if (( ${#parts[@]} == 0 )); then
        _log_error "Splitting the PDF created no files"
        return 1
    fi

    local number=1
    local part
    for part in "${parts[@]}"; do
        mv "${part}" "${output_prefix}${number}.pdf" || return 1
        number=$(( number + 1 ))
    done

    rm -rf "${raw_dir}"
}

#######################################################################################################################
# Lays the pages of an overlay PDF on top of the pages of a PDF file: page 1 of the overlay on page 1, page 2 on page
# 2 and so on. Pages without a counterpart in the overlay stay unchanged.
#
# The overlay page is not scaled if it has the same size and rotation as the page below.
#
# Usage:
#   _pdf_overlay "in.pdf" "stamp.pdf" "out.pdf"
#
# Arguments:
#   $1: Input file
#   $2: PDF with the overlay pages
#   $3: Output file
# Returns:
#   0 on success, otherwise the exit code of qpdf
#######################################################################################################################
function _pdf_overlay()
{
    _qpdf_run "${1}" --overlay "${2}" -- "${3}"
}

#######################################################################################################################
# Parse a comma-separated range string (e.g., "1-3,5,8-10") into individual pages.
#
# Usage:
#
# Arguments:
#   $1 - The range string (e.g., "1-3,5")
#   $2 - (Optional) Max pages of the PDF to validate against bounds
# Outputs:
#   - Prints a space-separated list of valid pages
# Returns:
#   0 if successful, 1 if parsing fails or bounds are exceeded
#######################################################################################################################
function _pdf_parse_ranges()
{
    local range_string="${1:-}"
    local max_pages="${2:-}"

    local -a parsed_pages=()

    if [[ -z "$range_string" ]]; then
        _log_error "Range is empty."
        return 1
    fi

    # Split string into an array based on commas
    local -a parts
    IFS=',' read -ra parts <<< "$range_string"

    for part in "${parts[@]}"; do
        # remove white spaces (if user enters: "1-3, 5")
        part="${part// /}"

        if [[ "$part" =~ ^([1-9][0-9]*)-([1-9][0-9]*)$ ]]; then
            # case: range like 1-3
            local start="${BASH_REMATCH[1]}"
            local end="${BASH_REMATCH[2]}"

            if (( start > end )); then
                _log_error "Invalid range '$part' (start > end)."
                return 1
            fi

            if [[ -n "$max_pages" ]] && (( end > max_pages )); then
                _log_error "Range '$part' exceeds total pages ($max_pages)."
                return 1
            fi

            if (( end - start > 1000 )); then
                _log_error "Page range too large. Max page range is 1000."
                return 1
            fi

            for (( i=start; i<=end; i++ )); do
                parsed_pages+=("$i")
            done

        elif [[ "$part" =~ ^[1-9][0-9]*$ ]]; then
            # case: single page
            if [[ -n "$max_pages" ]] && (( part > max_pages )); then
                _log_error "Page '$part' exceeds total pages ($max_pages)."
                return 1
            fi
            parsed_pages+=("$part")

        else
            # case: invalid format
            _log_error "Error: Invalid format in range part '$part'."
            return 1
        fi
    done

    echo "${parsed_pages[@]}"
}

#######################################################################################################################
# Asserts that the given value is a supported rotation angle: 90, 180, 270 (clockwise) or -90, -180, -270
# (counterclockwise).
#
# Usage:
#   _pdf_assert_rotation_angle "-90"
#
# Arguments:
#   $1: The angle
# Outputs:
#   Outputs a message to STDERR if the assertion fails
# Returns:
#   0 on success, 1 on failure
#######################################################################################################################
function _pdf_assert_rotation_angle()
{
    _assert_matches_regex '^-?(90|180|270)$' "${1:-}" \
        "Invalid angle '${1:-}'. Allowed are 90, 180, 270 (clockwise) and -90, -180, -270 (counterclockwise)."
}

#######################################################################################################################
# Creates a copy of a PDF file in which the given pages are rotated. The angle is added to the current rotation of a
# page. A page that is given several times is rotated once (qpdf would rotate it once per occurrence).
#
# Usage:
#   _pdf_rotate_pages "in.pdf" "out.pdf" "-90" 1 3 5
#
# Arguments:
#   $1: Input file
#   $2: Output file
#   $3: Angle, see _pdf_assert_rotation_angle
#   $@: Page numbers
# Returns:
#   0 on success, otherwise the exit code of qpdf
#######################################################################################################################
function _pdf_rotate_pages()
{
    local -r input_file="${1}"
    local -r output_file="${2}"
    local angle="${3}"
    shift 3

    # without a sign qpdf sets the rotation instead of adding to it
    [[ "${angle}" == -* ]] || angle="+${angle}"

    local pages
    pages="$(printf '%s\n' "$@" | sort -n -u | tr '\n' ',')"

    _qpdf_run "${input_file}" "--rotate=${angle}:${pages%,}" -- "${output_file}"
}
