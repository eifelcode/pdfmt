# VHS tape of the demo GIF, see README.md in this directory. Run it from the root of the repository.
Output documents/pdfmt-demo.gif

# Look
Set Width 1200
Set Height 680
Set FontSize 18
Set FontFamily "Monospace"
Set LetterSpacing 0
Set LineHeight 1.3
Set Theme "Catppuccin Mocha"
Set Padding 10
Set BorderRadius 10
Set WindowBar Colorful
Set Shell "bash"

# Setup (hidden): prompt, "pdfmt" is the mock, work in an empty temporary directory
Set TypingSpeed 0ms
Hide
Type 'set_prompt() { if [ -n "$RESET_PROMPT" ]; then unset RESET_PROMPT; PS1="\[\033[01;32m\]❯ \[\033[00m\]"; else PS1="\n\[\033[01;32m\]❯ \[\033[00m\]"; fi; }'
Enter
Type "export PROMPT_COMMAND=set_prompt"
Enter
Type 'alias pdfmt="$PWD/documents/demo/pdfmt-demo.sh"'
Enter
Type 'cd "$(mktemp -d)"'
Enter
Type "RESET_PROMPT=1; clear"
Enter
Set TypingSpeed 60ms
Show

# Scan front and back pages
Type "pdfmt workflow run scan-duplex adf scanned.pdf"
Sleep 400ms
Enter
Sleep 2.5s

# Add OCR
Type "pdfmt ocr add scanned.pdf scanned-ocr.pdf"
Sleep 400ms
Enter
Sleep 2.5s

# Split into documents
Type "pdfmt split range scanned-ocr.pdf 1-3 1,4-5 1,6-8 contract_"
Sleep 400ms
Enter
Sleep 2.5s

# Show the result
Type "ls -1"
Sleep 400ms
Enter
Sleep 2.5s

# Still image of the end result, for places that do not allow GIFs
Screenshot documents/pdfmt-demo.png

# Pause before the loop
Sleep 3s
