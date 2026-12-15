#######################################################################################################################
# Reads the value of a key from a simple key=value config file.
#
# - Only exact key matches count (the key is not treated as a regex).
# - If a key occurs multiple times, the last one wins.
# - Surrounding whitespace and one pair of surrounding quotes (" or ') are removed; inner quotes are kept.
# - A missing file or key is not an error: the (optional) default is printed instead.
# - An option of this call (--<key>=<value>, see options.sh) wins over the config file.
#
# Usage:
#   _config_get_value "$file" "scan.device"
#   _config_get_value "$file" "scan.resolution" "300"
#
# Arguments:
#   $1: Config file
#   $2: Key
#   $3: (optional) Default value if the file or key does not exist
# Outputs:
#   The value
# Returns:
#   Always 0
#######################################################################################################################
function _config_get_value()
{
    local -r file="${1}"
    local -r key="${2}"
    local value="${3:-}"

    # an option of this call (--<key>=<value>, see options.sh) wins over the config file
    if _option_is_set "${key}"; then
        _option_get "${key}"
        return 0
    fi

    if [[ -f "${file}" ]]; then
        local line line_key line_value
        while IFS= read -r line || [[ -n "${line}" ]]; do
            line="${line%$'\r'}"
            [[ "${line}" == *=* ]] || continue

            line_key="${line%%=*}"
            line_key="${line_key#"${line_key%%[![:space:]]*}"}"
            line_key="${line_key%"${line_key##*[![:space:]]}"}"
            [[ "${line_key}" == "${key}" ]] || continue

            line_value="${line#*=}"
            line_value="${line_value#"${line_value%%[![:space:]]*}"}"
            line_value="${line_value%"${line_value##*[![:space:]]}"}"

            if [[ "${line_value}" =~ ^\"(.*)\"$ || "${line_value}" =~ ^\'(.*)\'$ ]]; then
                line_value="${BASH_REMATCH[1]}"
            fi
            value="${line_value}"
        done < "${file}"
    fi

    printf '%s\n' "${value}"
}

#######################################################################################################################
# Checks whether a config file contains a key (also with an empty value). Options of this call are not considered.
#
# Usage:
#   if _config_has_key "$file" "stamp.text.font.file"; then ...
#
# Arguments:
#   $1: Config file
#   $2: Key
# Returns:
#   0 if the file contains the key, 1 otherwise (also if the file does not exist)
#######################################################################################################################
function _config_has_key()
{
    local -r file="${1}"
    local -r key="${2}"

    [[ -f "${file}" ]] || return 1

    local line line_key
    while IFS= read -r line || [[ -n "${line}" ]]; do
        [[ "${line}" == *=* ]] || continue

        line_key="${line%%=*}"
        line_key="${line_key#"${line_key%%[![:space:]]*}"}"
        line_key="${line_key%"${line_key##*[![:space:]]}"}"
        [[ "${line_key}" == "${key}" ]] && return 0
    done < "${file}"

    return 1
}

function _config_load_scan()
{
    local -r config_dir="${HOME}/.config/pdfmt"
    local -r config_file="${config_dir}/scan.conf"

    if [[ ! -f "${config_file}" ]]; then
        mkdir -p "$config_dir"
        local -r auto_device="$(scanimage -f "%d" 2>/dev/null | head -n 1 || true)"
        cat <<EOF > "$config_file"
# Config for command: scan
# =====================================================================================================================
# The name/path to your default scanner device. This can be determined by: scanimage -f "%d" | head -n 1
scan.device=${auto_device}

# Sources for Automated Document Feeder and Flatbed
scan.source.adf=ADF
scan.source.flatbed=Flatbed

# Resolution in DPI (100, 200, 300, 600)
scan.resolution=300

# Scan mode (e.g. Lineart, Gray, Color)
scan.mode=Color

# Default paper format (e.g., A4, A5)
scan.paper.format=A4

EOF
    fi

    local value=
    value="$(_config_get_value "$config_file" "scan.device")";          export SCAN_DEVICE="$value"
    value="$(_config_get_value "$config_file" "scan.source.adf")";      export SCAN_SOURCE_ADF="$value"
    value="$(_config_get_value "$config_file" "scan.source.flatbed")";  export SCAN_SOURCE_FLATBED="$value"
    value="$(_config_get_value "$config_file" "scan.resolution")";      export SCAN_RESOLUTION="$value"
    value="$(_config_get_value "$config_file" "scan.mode")";            export SCAN_MODE="$value"
    value="$(_config_get_value "$config_file" "scan.paper.format")";    export SCAN_PAPER_FORMAT="$value"
}

function _config_load_stamp_text()
{
    local -r config_dir="${HOME}/.config/pdfmt"
    local -r config_file="${config_dir}/stamp_text.conf"

    if [[ ! -f "${config_file}" ]]; then
        mkdir -p "$config_dir"

        cat <<EOF > "$config_file"
# Config for command: stamp text
# =====================================================================================================================
# Font of the stamp.
#
# Only the standard fonts of PDF can be used. Every PDF viewer provides them, so they do not have to be embedded:
#
#   Helvetica      Helvetica-Bold   Helvetica-Oblique   Helvetica-BoldOblique
#   Times-Roman    Times-Bold       Times-Italic        Times-BoldItalic
#   Courier        Courier-Bold     Courier-Oblique     Courier-BoldOblique
#
# TrueType fonts (TTF) and other font files are NOT possible, because they would have to be embedded into the PDF.
# The text of the stamp can contain the Latin characters of Windows-1252 (e.g. German umlauts, accents, euro sign).
stamp.text.font=Helvetica-Bold

# Font size in points
stamp.text.font.size=22

# Font color as #RRGGBB
stamp.text.font.color="#DC143C"

# Position on the page: topleft, topright, bottomleft, bottomright or center
stamp.text.position=topright

# Distance of the text to the edges of the page in points (1 point = 1/72 inch = 0.35 mm)
stamp.text.margin=40

# Dark shadow behind the text: yes or no
stamp.text.shadow=yes

EOF
    fi

    local value=
    value="$(_config_get_value "$config_file" "stamp.text.font" "Helvetica-Bold")";     export STAMP_TEXT_FONT="$value"
    value="$(_config_get_value "$config_file" "stamp.text.font.size" "22")";            export STAMP_TEXT_FONT_SIZE="$value"
    value="$(_config_get_value "$config_file" "stamp.text.font.color" "#DC143C")";      export STAMP_TEXT_FONT_COLOR="$value"
    value="$(_config_get_value "$config_file" "stamp.text.position" "topright")";       export STAMP_TEXT_POSITION="$value"
    value="$(_config_get_value "$config_file" "stamp.text.margin" "40")";               export STAMP_TEXT_MARGIN="$value"
    value="$(_config_get_value "$config_file" "stamp.text.shadow" "yes")";              export STAMP_TEXT_SHADOW="$value"

    # config files of earlier versions set a font file, which is not supported anymore (no TrueType fonts)
    STAMP_TEXT_FONT_FILE_CONFIGURED="no"
    if _config_has_key "$config_file" "stamp.text.font.file"; then
        STAMP_TEXT_FONT_FILE_CONFIGURED="yes"
    fi
    export STAMP_TEXT_FONT_FILE_CONFIGURED
}

function _config_load_workflow()
{
    local -r config_dir="${HOME}/.config/pdfmt"
    local -r config_file="${config_dir}/workflow.conf"
    local -r workflow_dir="${HOME}/.local/share/pdfmt/workflows"

    if [[ ! -f "${config_file}" ]]; then
        mkdir -p "$config_dir"
        cat <<EOF > "$config_file"
# Config for command: workflow
# =====================================================================================================================
# List of directories separated by : where your workflow scripts are located.
workflow.paths=${workflow_dir}

EOF

        mkdir -p "${workflow_dir}"
        cat <<EOF > "${workflow_dir}/echo"
#!/usr/bin/env bash
# =====================================================================================================================
# Write arguments to the standard output
#
# Usage:
#   echo [string ...]
#
# Workflow steps:
#   - Writes any specified argument to the standard output
# =====================================================================================================================

echo "\$@"

EOF
        chmod +x "${workflow_dir}/echo"
    fi

    local value=
    value="$(_config_get_value "$config_file" "workflow.paths")";       export WORKFLOW_PATHS="$value"
}

function _config_load_ocr()
{
    local -r config_dir="${HOME}/.config/pdfmt"
    local -r config_file="${config_dir}/ocr.conf"

    if [[ ! -f "${config_file}" ]]; then
        mkdir -p "$config_dir"
        cat <<EOF > "$config_file"
# Config for command: ocr
# =====================================================================================================================
# Language code(s) used for OCR text recognition (three letters, e.g. eng, deu, fra, chi_sim).
# Tesseract can use several languages at once, joined with +, e.g. deu+eng.
# The plugins below (RapidOCR, EasyOCR) use only one language code, e.g. deu.
ocr.language=eng

# Used OCRmyPDF plugin.
# Default: -empty- (Tesseract will be used)
# Possible options if installed:
# - ocrmypdf_rapidocr
# - ocrmypdf_easyocr
ocr.plugin=

EOF
    fi

    local value=
    value="$(_config_get_value "$config_file" "ocr.language")"; export OCR_LANGUAGE="$value"
    value="$(_config_get_value "$config_file" "ocr.plugin")";   export OCR_PLUGIN="$value"
}
