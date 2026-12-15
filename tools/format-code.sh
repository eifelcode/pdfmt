#!/usr/bin/env bash
# =====================================================================================================================
# Script: format-code.sh
#
# Description:
# Automatically formats and standardizes shell scripts (*.sh) within the specified target directories.
#
# Operations performed on *.sh files:
# - Ensures a single newline at the end of files
# - Replaces tabs with 4 spaces
# - Normalizes shebangs to '#!/usr/bin/env bash'
# - Removes trailing whitespaces at the end of each line
# - Removes trailing empty lines at the end of files
# - Normalizes comment formatting by ensuring a space after '#'
#
# The script works on Linux (GNU tools) and on macOS (BSD tools): it only uses find, awk, cat and cmp in a portable
# way and does not use "sed -i", which differs between GNU and BSD. Only files that change are written.
#
# Usage:
# ./format-code.sh
#
# The directories are relative to the current directory, so run it in the root of the repository (tests run it in a
# temporary directory).
# =====================================================================================================================
set -euo pipefail

readonly DIRECTORIES=("sources" "tests" "tools")

# Formats the file given as argument and prints the result to STDOUT.
#
# LC_ALL=C: the files contain UTF-8 characters (umlauts, "€"), which are processed as bytes, so awk can not fail on
# them in an UTF-8 locale.
function format_file()
{
    LC_ALL=C awk '
        {
            line = $0

            # replace tabs with spaces
            gsub(/\t/, "    ", line)

            # remove trailing whitespace
            sub(/ +$/, "", line)

            # normalize the shebang
            if (NR == 1 && line ~ /^#!/) {
                line = "#!/usr/bin/env bash"
            }

            # a space after "#" of a comment, but not for shebangs ("#!"), double hashes ("##") and empty comments ("#")
            if (match(line, /^ *#/) && length(line) > RLENGTH && substr(line, RLENGTH + 1, 1) !~ /[#! ]/) {
                line = substr(line, 1, RLENGTH) " " substr(line, RLENGTH + 1)
            }

            # empty lines are only printed if a line with text follows, so there are none at the end of the file
            if (line == "") {
                empty_lines++
                next
            }

            while (empty_lines > 0) {
                print ""
                empty_lines--
            }
            print line
        }
    ' "${1}"
}

function main()
{
    local directory
    local file
    local changed=0

    # (global, because the trap runs after the function)
    FORMATTED_FILE="$(mktemp)"
    trap 'rm -f -- "${FORMATTED_FILE}"' EXIT

    for directory in "${DIRECTORIES[@]}"; do
        [[ -d "${directory}" ]] || continue

        while IFS= read -r -d '' file; do
            format_file "${file}" > "${FORMATTED_FILE}"

            # write only if something changes (keeps the modification time, the mode and the owner of the other files)
            if ! cmp -s "${file}" "${FORMATTED_FILE}"; then
                cat "${FORMATTED_FILE}" > "${file}"
                echo "Formatted: ${file}"
                changed=$(( changed + 1 ))
            fi
        done < <(find "${directory}" -type f -name "*.sh" -print0)
    done

    echo "${changed} file(s) formatted"
}

main "$@"
