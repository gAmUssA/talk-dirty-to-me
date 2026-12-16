# 0061. Compose the install window on the disk image

## Status

accepted

## Date

2026-12-15

## Context

A plain disk image leaves the drag gesture unexplained. A screenshot of the app and folder would create false targets. Finder automation depends on a desktop and Automation permission. The protected runner must produce the same layout without either.

## Decision

Use AppKit to typeset English and Russian instructions and draw the waveform arrow over the original artwork. Store both 768 × 512 and 1536 × 1024 pixel representations in one TIFF at 768 × 512 points. Finder draws the actual app, Applications shortcut and localized labels. Use the app's icon for the volume.

On a private writable HFS+ mount, use locked build tools `ds-store` and `mac-alias` to record icon view, the 768 × 544 window, 112-point icons and the image alias. Preserve the file ID and remove the builder's temporary path. Include the three background color fields that Finder requires even in picture mode. Convert to read-only UDZO before signing. Verify the remounted image in both distribution paths.

## Consequences

Installing still takes one drag. The app and its users have no Python dependency. Building an image requires Python 3.11 or newer and uv. Finder preferences can expose additional bars. Recheck the real window after changing the artwork, OS, window bounds or coordinates. See the [visual check](../RELEASING.md#check-the-installer-in-finder).
