# 0039. Report model downloads separately from verified installation

## Status

superseded by [0072](0072-resumable-model-downloads.md)

## Date

2026-12-14

## Context

The [model store](0005-model-storage.md) can install a single large file or a directory of smaller files. On macOS 27 the async URLSession download of GigaAM completed without any intermediate download delegate callbacks. Setup stayed at 0% for the entire transfer. File completion alone provides little feedback for large downloads.

## Decision

Keep the async downloader and observe the Foundation task’s received byte count for the lifetime of each file transfer. Report whole MiB crossings against the manifest’s expected total, including previously verified files. Reserve the final completion event for a verified revision in its destination. Setup and Storage share the same transfer owner. Discard late callbacks from a cancelled attempt even when its replacement targets the same model.

Cancel pending downloads on quit and await local download cleanup alongside model retirement. Keep partial files out of the installation directory. A retry starts a new transfer.

## Consequences

Visible progress can advance even if the server omits a content length. A failed checksum or cancelled download still leaves the model unavailable. Retest the progress events when Foundation changes, including a large single file and cancellation followed by a retry.
