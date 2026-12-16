function command_security_help()
{
    cat <<TEXT
Manage passwords and permissions of a PDF

Usage:
  pdfmt security <command> [arguments]

Commands:
  remove        Remove all passwords and restrictions
  set           Set the passwords and permissions
  show          Show the encryption and the permissions

General Commands:
  help          Display this help message

A PDF can have two passwords: the user password is needed to open the file, the owner password protects the
permissions (printing, copying, ...). New files are always encrypted with AES-256.

TEXT
}
