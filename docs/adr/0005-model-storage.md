# 0005. Make model storage movable and explicit

## Status

accepted

## Date

2026-12-14

## Context

A removable drive may go away during a session. Falling back to the boot drive can silently duplicate gigabytes. A partial model can also cause a decode failure.

## Decision

The app and setup utility use one versioned model location file in Application Support. Only an explicit folder selection changes it. The model manager creates a private staging directory on the selected volume, checks each file, and publishes a revision-specific directory with a single rename. A missing configured root is an error.

## Consequences

Existing weights survive app updates and reconnection. A new catalog revision gets a separate directory. Unknown configuration versions must produce an error. Switching folders leaves previous files intact. Apple controls storage for its own speech and language assets.
