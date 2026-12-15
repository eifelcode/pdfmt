#!/usr/bin/env bash
# =====================================================================================================================
# Script: generate-pdf-image.sh
#
# Description:
# Generates an A4 PDF embedding a PNG image centered. Keeps natural size if it fits, or scales it down proportionally
# to fit within A4 bounds using ImageMagick, with a white background.
#
# The PDF is not written by ImageMagick, because its security policy forbids PDF files on many systems (e.g. Ubuntu,
# Linux Mint): ImageMagick creates a JPEG, which is embedded by the PDF writer of pdfmt (the one `pdfmt scan` uses).
#
# Usage:
# ./generate-pdf-image.sh <image.png> <output.pdf>
#
# Example:
# ./generate-pdf-image.sh image.png output.pdf
# =====================================================================================================================
set -euo pipefail

function main()
{
    if (( $# < 2 )); then
        echo "Usage:   $0 <image.png> <output.pdf>" >&2
        echo "Example: $0 tests/_data/sample.png output.pdf" >&2
        return 1
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1}"
    local -r output_file="${2}"

    local -r sources_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../sources/common" && pwd -P)"
    local file
    for file in log assert imagemagick pdf_image; do
        # shellcheck disable=SC1090
        source "${sources_dir}/${file}.sh"
    done


    # Verify
    # -----------------------------------------------------------------------------------------------------------------
    if [[ ! -f "${input_file}" ]]; then
        echo "ERROR: Image file not found at ${input_file}" >&2
        return 1
    fi

    _imagemagick_assert_installed || return 1


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    TEMP_DIR="$(mktemp -d)"
    trap 'rm -rf -- "${TEMP_DIR}"' EXIT

    # 595x842 pixels: the image on a white A4 page (72 dpi)
    _imagemagick_convert "${input_file}" \
        -resize '595x842>' \
        -gravity center \
        -background white \
        -alpha remove \
        -alpha off \
        -extent 595x842 \
        -strip \
        -quality 95 \
        "${TEMP_DIR}/page.jpg"

    _pdf_create_from_images "${output_file}" 210 297 "${TEMP_DIR}/page.jpg"
}

main "$@"
