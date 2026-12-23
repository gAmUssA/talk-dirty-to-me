# 0072. Resume model downloads on the selected volume

## Status

accepted

## Date

2026-12-23

## Context

A dropped connection, quit or disconnected drive used to lose an entire model transfer. The app and model tool can both write to the same folder. A newly mounted disk can reuse the saved path.

## Decision

Supersede [ADR 0039](0039-model-transfer-progress.md). Stream HTTPS responses into a private directory on the destination drive. Use [versioned staging names](../../Sources/DictationKit/STATE.md#partial-downloads) bound to the volume, folder, model and pinned assets. Only one installer, remover or discard operation may hold the directory lock. Check remaining space and reject links. Never fall back to another location.

On resume request the missing suffix with identity encoding. Only append a matching [206 Content-Range](https://www.rfc-editor.org/rfc/rfc9110.html#section-14.4) and enforce the exact response size. A full 200 restarts that file. Verify complete files locally, including any recovered after a crash. Check all pinned sizes and SHA-256 digests before the exclusive directory rename. A checksum mismatch discards just the failed asset.

Report whole MiB crossings and file boundaries. Only publication reports completion. Keep attempt identity checks in the shared UI owner. Pause and quit retain staging. Discard requires an explicit selection and matching inventory.

## Consequences

A paused transfer occupies disk space. Old revisions stay available for explicit cleanup. Older readers ignore the new hidden directories. The app needs a stable volume ID to start a download. Apple manages its own assets separately.
