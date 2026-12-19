# pdfmt - The PDF Multi-Tool

<p align="center">
    <a href="#installation">Installation</a> |
    <a href="#get-started">Get started</a> |
    <a href="#real-world-examples">Examples</a> |
    <a href="#workflows">Workflows</a> |
    <a href="#what-can-pdfmt-do">Commands</a> |
    <a href="#configuration">Configuration</a>
</p>

<p align="center">
    <img src="documents/pdfmt-demo.gif" alt="pdfmt scans a double-sided stack of paper, adds an OCR text layer and splits the result into several documents" width="800">
</p>

<p align="center">
    <a href="https://github.com/eifelcode/pdfmt/actions/workflows/snapshot.yaml"><img src="https://github.com/eifelcode/pdfmt/actions/workflows/snapshot.yaml/badge.svg" alt="Tests"></a>
    <a href="https://github.com/eifelcode/pdfmt/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-green.svg" alt="MIT Software License"></a>
</p>

**pdfmt** is a command-line toolkit for the PDF tasks you keep doing again and again.

Merge PDFs. Split them. Extract pages. Reorder documents. Scan from your scanner and OCR them. Add stamps. And when a task becomes repetitive, turn it into a reusable workflow.

No GUI required. No cloud upload required. Just your PDFs, your terminal, and the tools you already use.

> **MT stands for Multi-Tool.**
> pdfmt brings many small PDF operations together behind one consistent command-line interface.

A project from [eifelcode.com](https://www.eifelcode.com).

---

## Why pdfmt?

Working with PDFs often means reaching for a different tool for every little task:

* "I only need pages 2, 4 and 6."
* "I need to split this 100-page PDF."
* "I scanned the front and back separately. Now I need to put them back together."
* "I need to merge these five documents."
* "I need to add a processed stamp."
* "I need to OCR my documents."
* "I have to do this every week."

`pdfmt` is designed for exactly these situations.

Instead of remembering a collection of different commands, options, pipes and tools, you can use one interface:

```bash
pdfmt <command> <subcommand> [arguments]
```

And because `pdfmt` is a command-line tool, it works just as well interactively as it does in scripts and automated workflows.

---

## Installation

### Requirements

`pdfmt` runs on **Linux**, **macOS** and on Windows with **WSL**, and requires **Bash 4.3 or newer**.

The required runtime tools are:

| Program                                                       | Linux         | macOS           | Used for                                        |
|---------------------------------------------------------------|---------------|-----------------|-------------------------------------------------|
| [Bash](https://www.gnu.org/software/bash/) >= 4.3             | `bash`        | `bash`          | Running `pdfmt`                                 |
| [ImageMagick](https://imagemagick.org/)                       | `imagemagick` | `imagemagick`   | Scanning (converts the scanned images)          |
| [SANE](https://sane-project.org/)                             | `sane-utils`  | `sane-backends` | Scanning                                        |
| [OCRmyPDF](https://github.com/ocrmypdf/OCRmyPDF)              | `ocrmypdf`    | `ocrmypdf`      | OCR operations                                  |
| [QPDF](https://qpdf.sourceforge.io/) >= 11                    | `qpdf`        | `qpdf`          | PDF page operations and annotations             |
| [jq](https://jqlang.org/)                                     | `jq`          | `jq`            | Annotations, stamps, OCR, `security`            |
| [Poppler](https://poppler.freedesktop.org/)                   | `poppler-utils` | `poppler`     | Reading text (`ocr add`, `ocr exists`, `ocr show`) |

Not every command requires every dependency. For example, SANE is only needed for the `scan` command and OCRmyPDF is only needed for `ocr add`. OCR in other languages than English needs the language data of Tesseract (e.g. `tesseract-ocr-deu` on Debian/Ubuntu, `tesseract-lang` with Homebrew).

#### Linux

On Debian/Ubuntu:

```bash
sudo apt install bash imagemagick sane-utils ocrmypdf qpdf jq poppler-utils
```

Other Linux distributions may use different package names.

#### macOS

Using Homebrew:

```bash
brew install bash imagemagick sane-backends ocrmypdf qpdf jq poppler
```

macOS ships with Bash 3.2, which is too old for `pdfmt`. Make sure a newer Bash version is available.

---

### Install pre-built binary from GitHub

Download the latest release binary directly via terminal:

```bash
# Download the latest binary and its checksum
curl -fsSLO https://github.com/eifelcode/pdfmt/releases/latest/download/pdfmt
curl -fsSLO https://github.com/eifelcode/pdfmt/releases/latest/download/pdfmt.sha256

# Verify the download (prints "pdfmt: OK"; on macOS use: shasum -a 256 -c pdfmt.sha256)
sha256sum -c pdfmt.sha256

# Make it executable
chmod +x pdfmt

# Move it to your PATH (e.g., /usr/local/bin or ~/.local/bin)
sudo mv pdfmt /usr/local/bin/
```
Alternatively, visit the [Releases Page](https://github.com/eifelcode/pdfmt/releases) to manually download the `pdfmt` file (and `pdfmt.sha256`) for a specific version.

### Install from source

Clone the repository and use the included Makefile to build and install `pdfmt` into `/usr/local/bin`:

```bash
make
sudo make install
```

### Bash completion

`make install` installs the completion for commands, options and PDF files. If you downloaded the binary, you can add it yourself (it needs the package `bash-completion`):

```bash
mkdir -p ~/.local/share/bash-completion/completions
curl -fsSL https://raw.githubusercontent.com/eifelcode/pdfmt/main/completions/pdfmt.bash -o ~/.local/share/bash-completion/completions/pdfmt
```

The completion is for Bash. It becomes active in a new shell.

---

## Get started

No configuration needed, you can immediately start working with your PDFs.

### Merge documents

```bash
pdfmt merge all cover.pdf report.pdf appendix.pdf complete.pdf
```

### Split a PDF into individual pages

```bash
pdfmt split all document.pdf page_
```

This creates:

```text
page_1.pdf
page_2.pdf
page_3.pdf
...
```

### Extract pages

```bash
pdfmt extract range document.pdf 1-3,7,10-12 extracted.pdf
```

### Remove pages

```bash
pdfmt remove range document.pdf 5,8-10 cleaned.pdf
```

### Rotate pages

```bash
pdfmt rotate all document.pdf 90 rotated.pdf
pdfmt rotate range document.pdf 2,5-7 -90 rotated.pdf
```

### Passwords and permissions

```bash
pdfmt security show document.pdf
pdfmt security remove protected.pdf free.pdf
pdfmt security set document.pdf locked.pdf print,copy --ask
```

### Reorder pages

```bash
pdfmt sort reverse document.pdf reversed.pdf
```

And when you need something more complex, combine these commands into a workflow.

---

## Real-world examples

`pdfmt` is particularly useful when several simple PDF operations need to be combined.

### Scan a stack of single-page documents

You have a stack of invoices or delivery notes. Your scanner can scan the entire stack, but each document should become its own PDF.

```bash
pdfmt scan adf invoices.pdf
pdfmt split all invoices.pdf invoice_
```

You now have:

```text
invoice_1.pdf
invoice_2.pdf
invoice_3.pdf
...
```

No need to scan every document individually.

---

### Scan double-sided documents without a duplex scanner

Your scanner has an ADF, but it cannot scan both sides automatically.

Scan the front sides:

```bash
pdfmt scan adf front.pdf
```

Turn the stack over and scan the back sides:

```bash
pdfmt scan adf back.pdf
```

Then reconstruct the correct page order:

```bash
pdfmt merge duplex front.pdf back.pdf documents.pdf
```

If every physical document consists of two pages, split the result into individual documents:

```bash
pdfmt split length documents.pdf 2 document_
```

You end up with:

```text
document_1.pdf
document_2.pdf
document_3.pdf
...
```

---

### Split documents with different page counts

Sometimes a scanned PDF contains several documents with different lengths.

For example, if the first document consists of pages 1–4 and 6, the second of pages 7–10, and the third of pages 11–12:

```bash
pdfmt split range documents.pdf 1-4,6 7-10 11-12 document_
```

The result is:

```text
document_1.pdf
document_2.pdf
document_3.pdf
```

Each output can contain a completely different page range.

---

### Reuse a cover page

You can also include the same page in several output documents:

```bash
pdfmt split range document.pdf 1-7 1,8-10 1,11-14 split_doc_
```

Here, page 1 becomes part of every resulting PDF.

---

### Add an OCR text layer to a PDF document

If you have scanned documents, you can simply add an OCR text layer and then search for text within those PDFs:

```bash
# add the OCR text layer
pdfmt ocr add file-without-ocr.pdf file-with-ocr.pdf

# show the OCR text layer (to use with grep)
pdfmt ocr show file-with-ocr.pdf
```

Pages that already contain text are skipped (text of annotations, like a comment on a scan, does not count). The result is a PDF/A file, except for files with annotations: PDF/A does not allow all of them, so these files stay normal PDF files and keep their annotations. If the text recognition was bad (e.g. because of the wrong language), remove the text layer and add it again:

```bash
pdfmt ocr remove file-with-bad-ocr.pdf file-without-ocr.pdf
pdfmt ocr add file-without-ocr.pdf file-with-ocr.pdf --ocr.language=deu
```

`ocr remove` removes the invisible text of OCRmyPDF and Tesseract, the pages look the same afterwards. Text layers of other programs and pages that also contain other text (e.g. a stamp) are not touched.

---

### Mark an invoice as processed

You received an invoice as a PDF and want to mark it as processed:

```bash
pdfmt stamp text invoice.pdf "Paid on 2026-08-28" invoice-paid.pdf
```

The result is a new PDF with the stamp applied.

---

## Workflows

Sometimes one command isn't enough.

A **workflow** lets you turn several `pdfmt` commands into one reusable command.

For example, scanning both sides of a document with a scanner that does not support hardware duplex scanning normally requires several steps:

1. Scan the front.
2. Turn the paper stack around.
3. Scan the back.
4. Put the pages back into the correct order.
5. Clean up temporary files.

With a workflow, all of that can become:

```bash
pdfmt workflow run scan-duplex adf output.pdf
```

A workflow is simply an executable shell script like this one, a simplified version of `scan-duplex` from the official [pdfmt-workflows](https://github.com/eifelcode/pdfmt-workflows) repository (see also pre-defined workflows below):

```bash
#!/usr/bin/env bash
#
# Scan both sides of a document and merge them into a single PDF.

set -e

# the scans are stored in a temporary directory, which is removed at the end (also after an error)
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

pdfmt scan "$1" "$tmp/front.pdf"
read -r -p "Turn the paper stack and press ENTER to continue..."
pdfmt scan "$1" "$tmp/back.pdf"
pdfmt merge duplex "$tmp/front.pdf" "$tmp/back.pdf" "$2"
```

This is intentionally simple. Workflows are just shell scripts, so you can combine `pdfmt` with other command-line tools as well.

### List available workflows

```bash
pdfmt workflow list
```

### Inspect a workflow

```bash
pdfmt workflow info scan-duplex
```

### Create your own workflow

Place an executable script in one of your configured workflow directories:

```text
~/.local/share/pdfmt/workflows/
└── my-workflow
```

The third line is used as the workflow description:

```bash
#!/usr/bin/env bash
# =============================...
# My custom PDF workflow.
#
# ...
```

Then run it like any other `pdfmt` command:

```bash
pdfmt workflow run my-workflow ...
```

This makes workflows useful for anything you find yourself doing repeatedly.

---

### Pre-defined workflows

If you don't want to write workflows from scratch, check out the official [pdfmt-workflows](https://github.com/eifelcode/pdfmt-workflows) repository for ready-to-use community scripts.

Workflows are ordinary shell scripts that run with your permissions, so take a look at a script before you run it.

To install a pre-defined workflow, download the script into your local workflows directory and make it executable:

```bash
WORKFLOW_NAME=scan-duplex  #< Name of the workflow to install

# Download and install workflow
mkdir -p ~/.local/share/pdfmt/workflows
curl -fsSL https://raw.githubusercontent.com/eifelcode/pdfmt-workflows/main/workflows/$WORKFLOW_NAME -o ~/.local/share/pdfmt/workflows/$WORKFLOW_NAME
chmod +x ~/.local/share/pdfmt/workflows/$WORKFLOW_NAME
```

---

## What can pdfmt do?

Below is a quick overview of all available commands. To get detailed usage instructions for a specific command, simply run `pdfmt <command> help`.

| Category       | Command             | Description                                                        |
|:---------------|:--------------------|:-------------------------------------------------------------------|
| **Annotation** | `annotation help`   | Help of category *Annotation*                                      |                
|                | `annotation list`   | List all annotation types present in a PDF document                |
|                | `annotation remove` | Remove annotations from a PDF document                             |
|                | `annotation show`   | Show annotation details into plain text format                     |
| **Extract**    | `extract even`      | Extract all even-numbered pages                                    |
|                | `extract help`      | Help of category *Extract*                                         |
|                | `extract odd`       | Extract all odd-numbered pages                                     |
|                | `extract range`     | Extract a specific range of pages (e.g., 1-5) into a new PDF       |
| **Merge**      | `merge all`         | Combine PDFs into a single document                                |
|                | `merge duplex`      | Interleave two PDFs (front/back scans) into one duplex document    |
|                | `merge help`        | Help of category *Merge*                                           |
|                | `merge insert`      | Insert a PDF into another document at a specific page              |
| **OCR**        | `ocr add`           | Add an OCR text layer to a PDF document                            |
|                | `ocr exists`        | Check if a PDF document contains an OCR/text layer                 |
|                | `ocr help`          | Help of category *Ocr*                                             |
|                | `ocr remove`        | Remove the OCR text layer of a PDF document                        |
|                | `ocr show`          | Display the extracted OCR text layer of a PDF document             |
| **Remove**     | `remove even`       | Remove all even-numbered pages                                     |
|                | `remove help`       | Help of category *Remove*                                          |
|                | `remove odd`        | Remove all odd-numbered pages                                      |
|                | `remove range`      | Remove a specific range of pages (e.g., 1-5)                       |
| **Rotate**     | `rotate all`        | Rotate all pages                                                   |
|                | `rotate even`       | Rotate all even-numbered pages                                     |
|                | `rotate help`       | Help of category *Rotate*                                          |
|                | `rotate odd`        | Rotate all odd-numbered pages                                      |
|                | `rotate range`      | Rotate a specific range of pages (e.g., 1-5)                       |
| **Scan**       | `scan adf`          | Scan documents from ADF (automatic document feeder) into a new PDF |
|                | `scan flatbed`      | Scan documents from flatbed scanner into a new PDF                 |
|                | `scan help`         | Help of category *Scan*                                            |
| **Security**   | `security help`     | Help of category *Security*                                        |
|                | `security remove`   | Remove all passwords and restrictions                              |
|                | `security set`      | Set the passwords and permissions                                  |
|                | `security show`     | Show the encryption and the permissions                            |
| **Sort**       | `sort duplex`       | Reorder a single PDF containing consecutive front and back scans   |
|                | `sort help`         | Help of category *Sort*                                            |
|                | `sort move`         | Move specific pages to a new position within the PDF               |
|                | `sort random`       | Shuffle the pages of a PDF into a random order                     |
|                | `sort reverse`      | Reverse the page order of a PDF                                    |
|                | `sort swap`         | Swap two specific pages within a PDF                               |
| **Split**      | `split all`         | Split a PDF into separate files, one for each page                 |
|                | `split help`        | Help of category *Split*                                           |
|                | `split length`      | Split a PDF into chunks of a fixed number of pages                 |
|                | `split range`       | Split a PDF into multiple files based on page ranges               |
| **Stamp**      | `stamp help`        | Help of category *Stamp*                                           |
|                | `stamp text`        | Add a custom text stamp to a PDF                                   |
| **Workflow**   | `workflow help`     | Help of category *Workflow*                                        |
|                | `workflow info`     | Shows information about a workflow                                 |
|                | `workflow list`     | Lists all available workflow scripts                               |
|                | `workflow run`      | Runs a workflow script                                             |
| **Misc**       | `help`              | Help of `pdfmt`                                                    |
|                | `version`           | Displays the version of `pdfmt`                                    |

---

## Good to know

* **Your input files are not modified.** Commands write a new file and refuse to overwrite existing ones, unless you pass `--force`.
* **Digital signatures do not survive.** A signature covers the exact content of a file, so a document that was merged, split, stamped or changed in any other way is no longer validly signed. Keep the signed original.
* **`ocr remove` only knows its own kind of text layer**: the one of OCRmyPDF and Tesseract. Text layers of other programs (e.g. Acrobat or the firmware of a scanner) are not removed.
* **OCR first, stamp second.** A stamped page contains text, and `ocr add` skips pages that already contain text.
* **Stamps support Latin characters** (Windows-1252). Cyrillic, Greek or Chinese text is rejected.

---

## Configuration

`pdfmt` creates configuration files when they are needed. This means you can start using commands without having to configure everything beforehand.

Configuration files are stored below:

```text
~/.config/pdfmt/
```

### Overwriting existing files

`pdfmt` does not overwrite existing files by default. The option `--force` overwrites existing output files:

```bash
pdfmt sort reverse input.pdf output.pdf --force
```

The files that are read by the command are never overwritten, so `pdfmt extract range input.pdf 1-3 input.pdf --force` is rejected with an error. The commands that write files list `--force` in their help.

### Password protected PDF files

All commands work with protected PDF files. If a file needs a password to open, `pdfmt` asks for it:

```bash
pdfmt extract range contract.pdf 1-3 excerpt.pdf
# Password for contract.pdf:
```

For scripts, the password can be given with a file or with an environment variable. There is intentionally no option for the password itself, because command line arguments can be seen by other users of the system.

```bash
pdfmt extract range contract.pdf 1-3 excerpt.pdf --password-file=password.txt
PDFMT_PASSWORD="..." pdfmt extract range contract.pdf 1-3 excerpt.pdf
```

The same works for workflows: all `pdfmt` calls of a workflow use the password of `pdfmt workflow run`. Without one, you are asked once if an argument of the workflow is a protected file.

**The protection stays.** Files created from a protected document get the same passwords and the same permissions (e.g. "printing not allowed"), also PDF files that only restrict permissions and open without a password. Note:

- Merging fails if the input files are protected differently. A protected and an unprotected file can be merged, the result is protected.
- `pdfmt` only writes AES-256 encryption. Files with older encryption (RC4, AES-128) can be read (`ocr show`, `annotation list`, ...), but no new files are created from them. Remove the old encryption with `pdfmt security remove` or replace it with `pdfmt security set` first.
- While a command runs, a decrypted copy exists in a private temporary directory. It is removed when the command ends.
- `pdfmt ocr exists` exits with code `2` if the file can not be opened (`1` means that the file has no text).

### Setting passwords and permissions

A PDF can have two passwords: the **user password** is needed to open the file, the **owner password** protects the permissions. `pdfmt security set` always describes the complete new state of the file: the owner password is required, the user password is optional, and the last argument lists what is allowed (`print`, `copy`, `modify`, `annotate`, `form`, `assemble`, or `all` / `none`).

```bash
# opens without a password, only printing and copying is allowed
pdfmt security set input.pdf output.pdf print,copy --ask

# needs a password to open
pdfmt security set input.pdf output.pdf all --owner-password-file=owner.txt --user-password-file=user.txt
```

`--ask` asks for the new passwords in the terminal. For scripts, use the password files or the environment variables `PDFMT_OWNER_PASSWORD` and `PDFMT_USER_PASSWORD`. The password to open the input file is given as usual (prompt, `--password-file` or `PDFMT_PASSWORD`).

`pdfmt security remove` removes all passwords and restrictions. Any password that opens the file is sufficient; files that only restrict permissions need none.

### Overriding settings for a single call

Every setting of the configuration files can be overridden for a single call with an option `--<setting>=<value>`. The configuration file stays unchanged.

For example, if the configuration says `A4` and you want to scan a single document in `A3`:

```bash
pdfmt scan adf output.pdf --scan.paper.format=A3
```

The options can be written before or after the command, and you can combine several of them:

```bash
pdfmt --scan.paper.format=A3 --scan.resolution=600 scan adf output.pdf
```

* The setting names are the keys of the configuration files (see below), prefixed with `--`. `pdfmt help` lists all of them, and the Bash completion completes them.
* A value belongs to the option with `=`. Values with spaces need quotes: `--workflow.paths="/a b:/c"`.
* An option has priority over the configuration file. Unknown options are rejected with an error message, so typos like `--scan.paper.fromat=A3` do not go unnoticed.
* `--` ends the options. Everything behind it is an argument, even if it starts with `--`. A stamp text that starts with `--` has to be written after it: `pdfmt stamp text input.pdf -- "--draft--" output.pdf`.

The options are also available as environment variables: `PDFMT_` plus the name in upper case, with `.` and `-` replaced by `_` (`PDFMT_SCAN_PAPER_FORMAT=A3 pdfmt scan adf output.pdf`). Options of the command line have priority over the environment.

Options given to `pdfmt workflow run` are passed on to the workflow script by the environment. `pdfmt` calls inside of the script use them too:

```bash
pdfmt workflow run scan-duplex adf output.pdf --scan.paper.format=A3
```

### Scanner configuration

The `scan` command uses:

```text
~/.config/pdfmt/scan.conf
```

The configuration includes:

| Setting               | Default   | Description       |
| --------------------- | --------- | ----------------- |
| `scan.device`         | -         | Scanner device    |
| `scan.source.adf`     | `ADF`     | ADF source        |
| `scan.source.flatbed` | `Flatbed` | Flatbed source    |
| `scan.resolution`     | `300`     | Resolution in DPI |
| `scan.mode`           | `Color`   | Scan mode         |
| `scan.paper.format`   | `A4`      | Paper format      |

The scanner device can be identified with:

```bash
scanimage -f "%d" | head -n 1
```

### Stamp configuration

The `stamp text` command uses:

```text
~/.config/pdfmt/stamp_text.conf
```

Available settings include:

| Setting                 | Default          | Description                                                           |
|-------------------------|------------------|-----------------------------------------------------------------------|
| `stamp.text.font`       | `Helvetica-Bold` | Font of the stamp, one of the standard PDF fonts (see below)          |
| `stamp.text.font.size`  | `22`             | Font size in points                                                   |
| `stamp.text.font.color` | `#DC143C`        | Color as `#RRGGBB`                                                    |
| `stamp.text.position`   | `topright`       | `topleft`, `topright`, `bottomleft`, `bottomright` or `center`        |
| `stamp.text.margin`     | `40`             | Distance to the edges of the page in points (1 point = 1/72 inch)     |
| `stamp.text.shadow`     | `yes`            | Dark shadow behind the text: `yes` or `no`                            |

The stamp is real text in the PDF (it can be selected and searched) and works with pages of any size, also rotated ones or with a crop box.

**Fonts:** Only the standard fonts of PDF can be used, because every PDF viewer provides them without embedding:

```text
Helvetica      Helvetica-Bold   Helvetica-Oblique   Helvetica-BoldOblique
Times-Roman    Times-Bold       Times-Italic        Times-BoldItalic
Courier        Courier-Bold     Courier-Oblique     Courier-BoldOblique
```

TrueType fonts (TTF) or other font files are **not** possible. The text of the stamp can contain the Latin characters of Windows-1252 (German umlauts, accents, euro sign, ...). Other characters, such as Cyrillic or Chinese ones, are rejected with an error message.

**Note:** Earlier versions used a font file (`stamp.text.font.file`). This setting is not supported anymore. `pdfmt stamp text` shows a warning if it is still in your configuration file and uses `Helvetica-Bold`; set `stamp.text.font` to get another font.

**Note:** If you want to OCR a scanned document and stamp it, run `pdfmt ocr add` first. A stamped page contains text, and `ocr add` skips pages that already contain text.

### Workflow configuration

The `workflow` command uses:

```text
~/.config/pdfmt/workflow.conf
```

Available settings include:

| Setting          | Default                          | Description                                                                 |
|------------------|----------------------------------|-----------------------------------------------------------------------------|
| `workflow.paths` | `~/.local/share/pdfmt/workflows` | List of directories separated by : where your workflow scripts are located  |

### OCR configuration

The `ocr` command uses:

```text
~/.config/pdfmt/ocr.conf
```

Available settings include:

| Setting        | Default | Description                                                             |
|----------------|---------|-------------------------------------------------------------------------|
| `ocr.language` | `eng`   | Language code(s) for OCR text recognition, e.g. `eng` or `deu+eng`.     |
| `ocr.plugin`   | ` `     | The OCRmyPDF engine plugin to be used. If empty Tesseract will be used. |

**Note:** Tesseract can combine several languages with `+` (`ocr.language=deu+eng`). The plugins (RapidOCR, EasyOCR) use only a single language code (`ocr.language=deu`); `pdfmt ocr add` rejects several languages for a plugin with an error message instead of silently recognizing only a part of the text.

**Note:** If a configured plugin like `ocrmypdf_rapidocr` is not installed on the system, `pdfmt ocr add` will exit with a clear error message rather than creating faulty PDFs.

#### Recommendation for OCR: RapidOCR or EasyOCR

`pdfmt` uses OCRmyPDF for text recognition, which also supports plugins. For optimal performance and accuracy (especially on CPUs and Intel Macs), the RapidOCR plugin is recommended. If you need maximum recognition quality on complex layouts and have a powerful GPU and RAM available, take a look at EasyOCR.

After installing your preferred plugin, you can enable it by updating the configuration file:

```bash
# Enable RapidOCR:
ocr.plugin=ocrmypdf_rapidocr
```

**Note:** If you get errors like `ValueError: Unsupported rec.lang_type='latin' for PP-OCRv6 small model.` ensure the correct model for RapidOCR is installed.

---

## Why I built this

When I took over the paperwork for my aging parents, I was facing a mountain of old documents and a Brother scanner with a document feeder that is quite fast, but only scans one side. Being happily frugal, I wasn't going to buy a duplex scanner while the one I had worked perfectly fine.

But sorting mixed stacks of single- and double-sided pages in GUI tools, clicking through menus and dragging pages around in previews, became a massive time sink. So I wrote a few small scripts to do the dirty work. Over time they grew into `pdfmt`: a lightweight and transparent command-line tool, without heavy frameworks or bloat.

It has handled thousands of documents since then and saved me weeks of time. If you are stuck in a similar paper hell, I hope it does the same for you.

---

## Development

`pdfmt` is an open-source project built with Bash.

The project is organized into small, isolated commands under `sources/command/`.

Tests use **bashunit** and shell scripts are checked with **ShellCheck**.

The required runtime tools for development are:

| Program                                     | Linux           | macOS        | Used for                   |
|---------------------------------------------|-----------------|--------------|----------------------------|
| [make](https://www.gnu.org/software/make/)  | `make`          | `make`       | Build and test automation  |
| [shellcheck](https://www.shellcheck.net/)   | `shellcheck`    | `shellcheck` | Shell script linting       |
| [bashunit](https://bashunit.com/)           | `bashunit`      | `bashunit`   | Unit and integration tests |
| [Poppler](https://poppler.freedesktop.org/) | `poppler-utils` | `poppler`    | Verifying PDF test results |


Run the complete test suite with:

```bash
make test
```

To contribute to `pdfmt`, see:

* [`CONTRIBUTE.md`](.github/CONTRIBUTE.md)
* [`PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md)
* [`RELEASE.md`](.github/RELEASE.md)

Bug reports, feature requests and contributions are welcome.

---

## License

`pdfmt` is licensed under the **MIT License**. See `LICENSE` for details.
