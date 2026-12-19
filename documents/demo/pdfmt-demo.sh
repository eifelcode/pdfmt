#!/usr/bin/env bash
# Mock of pdfmt for recording documents/pdfmt-demo.gif with VHS: prints the output of the demo commands, does nothing.
# Run it in an empty directory (the files for "ls" are created empty) and make it available as "pdfmt".

if [[ "$1" == "workflow" ]]; then
    for side in 1 2; do
        for page in 1 2 3 4; do
            echo "Scanning page ${page} ..."
            sleep 0.1
        done
        if (( side == 1 )); then
            echo ">>> Turn the paper stack and press ENTER to continue..."
            sleep 0.6
        fi
    done
    touch scanned.pdf
elif [[ "$1" == "ocr" ]]; then
    sleep 1
    touch scanned-ocr.pdf
elif [[ "$1" == "split" ]]; then
    for i in 1 2 3; do
        sleep 0.25
        echo "INFO: Creating contract_${i}.pdf with pages ${*:$(( i + 3 )):1} ..."
        touch "contract_${i}.pdf"
    done
fi
