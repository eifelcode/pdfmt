function command_security_set()
{
    if (( $# < 3 )); then
        _usage $# ask owner-password-file user-password-file password-file force <<TEXT
Set the passwords and permissions

Usage:
  pdfmt security set <input file> <output file> <permissions>

The result has exactly the given passwords and permissions, no matter how the input file was protected.

Permissions (what is allowed, comma-separated):
  print       Print the document
  copy        Copy text and images
  modify      Change the content
  annotate    Add comments
  form        Fill in form fields
  assemble    Insert, delete and rotate pages
  all         All of the above
  none        Nothing of the above

New passwords:
  The owner password is required, the user password is optional (without it the file opens without a password).
  They are read from --owner-password-file and --user-password-file, from the environment variables
  PDFMT_OWNER_PASSWORD and PDFMT_USER_PASSWORD, or asked for with --ask.
  (PDFMT_PASSWORD and --password-file are for the password that opens the input file.)

Examples:
  pdfmt security set input.pdf output.pdf print,copy --ask
  pdfmt security set input.pdf output.pdf all --owner-password-file=owner.txt --user-password-file=user.txt

TEXT
        return $?
    fi


    # Load
    # -----------------------------------------------------------------------------------------------------------------
    local -r input_file="${1:-}"
    local -r output_file="${2:-}"
    local -r permissions="${3:-}"


    # Validate
    # -----------------------------------------------------------------------------------------------------------------
    _assert_is_installed jq || return $?
    _assert_is_file "${input_file}" || return $?
    _assert_is_not_file "${output_file}" || return $?
    _pdf_security_assert_permissions "${permissions}" || return $?


    # Handle
    # -----------------------------------------------------------------------------------------------------------------
    # First the password of the input file, then the new ones (this is the order of the prompts)
    _pdf_open_inputs read "${input_file}" || return $?
    _pdf_work_dir_create || return $?
    _pdf_security_read_new_passwords || return $?

    _pdf_security_encrypt "${PDF_FILE}" "${output_file}" "${permissions}"
}
