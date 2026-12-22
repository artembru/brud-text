# 0010: The app offers to move its disk image to the Trash

- Status: accepted
- Date: 2026-12-22

## Context

After an install from the disk image, the image stays mounted and its file stays
where it was downloaded. A disk image can't run code, so only the installed app
can offer to clean up. Doing that means moving a file the app doesn't own.

## Decision

About a second after launch, an app in `/Applications` or `~/Applications` looks
for the mounted image it came from and asks once per build, in a sheet.

- The image is found with `hdiutil info -plist`, the system's own list of mounted
  images and their files. Nothing is searched for by name.
- It must be a regular `.dmg`, hold an app with the same bundle identifier,
  version, build and code hash, be the only match, and not have been written
  since it was mounted. Any doubt means no question.
- The volume is ejected normally, never by force; then the file is moved to the
  Trash, never deleted. A refusal leaves the file and is reported.
- `scripts/install.sh` starts the app with an argument that counts as already
  asked, since that copy came from the zip.

The rules are in `WorkspaceKit.InstallerCleanup`, with the system calls behind
`DiskImageSystem` so that tests mount and trash nothing.

## Consequences

- An image that was ejected before the first launch is never found.
- macOS may ask for access to Downloads, Desktop or Documents when the file is
  moved. The app doesn't avoid that; a refusal is reported like any other.
