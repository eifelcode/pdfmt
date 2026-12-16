#!/usr/bin/env bash

# Creates a copy of a PDF file with a free text annotation on the first page. The annotation draws the given text.
#
# Arguments: $1: input file, $2: output file, $3: text (letters only)
function add_free_text_annotation()
{
    qpdf --json=2 --json-key=qpdf "$1" > "$2.structure.json"

    local appearance
    appearance="$(printf 'BT /F1 24 Tf 5 15 Td (%s) Tj ET' "$3" | base64 | tr -d '\n')"

    jq --arg appearance "${appearance}" '.qpdf as [$head, $objects]
        | ([ $objects | to_entries[] | select((.value.value? | objects | .["/Type"]) == "/Page") ][0]) as $page
        | { qpdf: [ $head, {
            ($page.key): { value: ($page.value.value + { "/Annots": [ "9001 0 R" ] }) },
            "obj:9001 0 R": { value: {
                "/Type": "/Annot", "/Subtype": "/FreeText", "/Rect": [ 100, 100, 300, 150 ],
                "/DA": "u:/F1 24 Tf", "/AP": { "/N": "9002 0 R" } } },
            "obj:9002 0 R": { stream: {
                dict: {
                    "/Type": "/XObject", "/Subtype": "/Form", "/BBox": [ 0, 0, 200, 50 ],
                    "/Resources": { "/Font": { "/F1": { "/Type": "/Font", "/Subtype": "/Type1", "/BaseFont": "/Helvetica" } } } },
                data: $appearance } }
          } ] }' "$2.structure.json" > "$2.update.json"

    qpdf "$1" "$2" "--update-from-json=$2.update.json"
    rm -f -- "$2.structure.json" "$2.update.json"
}
