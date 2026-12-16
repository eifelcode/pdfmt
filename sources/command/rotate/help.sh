function command_rotate_help()
{
    cat <<TEXT
Rotate pages of a PDF

Usage:
  pdfmt rotate <command> [arguments]

Commands:
  all           Rotate all pages
  even          Rotate all even-numbered pages
  odd           Rotate all odd-numbered pages
  range         Rotate a specific range of pages (e.g., 1-5)

General Commands:
  help          Display this help message

The angle is 90, 180 or 270 (clockwise) or -90, -180, -270 (counterclockwise). It is added to the current rotation
of a page: rotating a page twice by 90 turns it upside down.

TEXT
}
