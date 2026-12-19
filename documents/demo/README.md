# Demo GIF

Everything to record `documents/pdfmt-demo.gif` of the main README. The same run creates `documents/pdfmt-demo.png`, a still image of the end result for places that do not allow GIFs.

| File              | Purpose                                                                                      |
|-------------------|----------------------------------------------------------------------------------------------|
| `pdfmt-demo.tape` | [VHS](https://github.com/charmbracelet/vhs) script: the look and the commands that are typed |
| `pdfmt-demo.sh`   | Mock of `pdfmt` with the shortened output of these commands (no scanner, no OCR)             |

The commands in the GIF are real, only the output is shortened to stay readable. The mock knows exactly the commands of the tape.

## Record

Install [VHS](https://github.com/charmbracelet/vhs#installation) and run from the root of the repository:

```bash
vhs documents/demo/pdfmt-demo.tape
```

The tape sets the mock up as `pdfmt` and works in an empty temporary directory. If you change the commands of the tape, change `pdfmt-demo.sh` too.
