# 0018. Keep pre-package settings readable across schema changes

## Status

accepted

## Date

2026-12-14

## Context

The setup utility already stored a folder on the external drive. App builds and existing evaluation fixtures use a version field. A new schema marker must not reset the location or invalidate existing recordings.

## Decision

Add schema_version 2 to the preference record, model location and corpus manifest. Preserve version 1 as a compatibility marker for pre-package readers. Accept legacy version 1 records without schema_version. The stores upgrade their own legacy records at read time without moving files. Treat externally supplied benchmark manifests as read-only. Reject unknown revisions. Use schema_version 1 for aggregate results.

## Consequences

The existing app and command-line tools can read compatible records throughout the transition. Keep the dual reader until a separate migration. Future schema changes require tests for current, legacy and unsupported versions. The data contracts live in Sources/DictationKit/STATE.md.
