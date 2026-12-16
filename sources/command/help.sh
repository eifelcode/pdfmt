function command_help()
{
    # all options with their descriptions (the commands list their own options in their help)
    local -r options="$(_options_describe ${OPTION_FLAGS[@]+"${OPTION_FLAGS[@]}"} "${OPTION_VALUES[@]}" "${OPTION_CONFIG_KEYS[@]}")"

    cat <<TEXT
pdfmt - PDF Multi-Tool for PDF manipulation (v${VERSION})

Usage:
  pdfmt <command> <subcommand> [arguments]

Core Commands:
  annotation    Perform simple annotation operations on a document
  extract       Save specific pages into a new PDF
  merge         Combine PDFs into a single document
  ocr           OCR operations for PDF files
  remove        Delete specific pages from a PDF
  rotate        Rotate pages of a PDF
  scan          Create PDFs directly from a scanner
  security      Manage passwords and permissions of a PDF
  split         Split a PDF into multiple files
  sort          Reorder pages within a PDF
  stamp         Add custom overlays (like dates, status marks) to your PDFs
  workflow      Workflow scripts make your daily PDF workflows easier

General Commands:
  help          Display this help message
  version       Show the current version of pdfmt

Examples:
  pdfmt split all input.pdf
  pdfmt merge duplex front.pdf back.pdf output.pdf
  pdfmt sort reverse input.pdf output.pdf
  pdfmt scan adf output.pdf

${options}

  Everything behind a single -- is no option anymore, even if it starts with --.
  Example: pdfmt scan adf output.pdf --scan.paper.format=A3

Use "pdfmt <command> help" for more information on a specific command.

For more info, visit https://www.eifelcode.com
TEXT
}
