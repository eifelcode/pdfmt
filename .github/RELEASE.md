# Release Process

Step-by-step guide for creating and publishing a new release.

1. **Prepare**
    1. Update the version number in the [`VERSION`](../VERSION) file on the `main` branch (e.g., `1.0.1`).
    2. Run tests to ensure everything works (`make test`, which also builds `dist/pdfmt` and runs a smoke test of it).
    3. Check the oldest supported Bash (4.3), which the CI does not test. Docker has to be running, the script builds Bash 4.3 in a container and runs the tests with it:

        ```bash
        tools/ci-local.sh ubuntu:24.04 4.3
        ```

    4. Commit and push the version bump to GitHub.
    5. Wait until the checks of the commit on `main` (workflow `snapshot`) are green.

2. **Create the GitHub Release**
    1. Go to [Draft a new release](https://github.com/eifelcode/pdfmt/releases/new).
    2. Create a new tag matching the version number **with** prefix `v` (e.g., `v1.0.1`).
    3. Set the release title to the version number **without** prefix `v` (e.g., `1.0.1`).
    4. Click on **Generate release notes**.
    5. Click on **Publish release**.

3. **Check the release files**

    The workflow `release` builds the files and attaches them to the release, you do not have to attach anything:

    * `pdfmt` - the program
    * `pdfmt-<version>.tar.gz` - the program in an archive
    * `pdfmt.sha256` - the checksum of the program

    The workflow fails if the tag does not match the content of the `VERSION` file (e.g., tag `v1.0.1`, but `VERSION` says `1.0.0`). Fix the version, delete the release and the tag, and publish it again.
