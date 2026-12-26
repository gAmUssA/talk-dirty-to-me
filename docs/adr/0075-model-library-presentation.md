# 0075. Separate model selection from installation

## Status

accepted

## Date

2026-12-25

## Context

The guide and AI Models used different pickers. Storage showed a single installed total even when an external drive held unfinished downloads. A progress fraction just below one can represent either a final chunk or a local check. Inferring success from that number would give a false confirmation on a checksum failure.

## Decision

Use one native SwiftUI chooser in Setup and AI Models. Selecting a name writes through the existing preferences controller. Download, resume and verify operate on the selected folder independently of the active engine. The bilingual shortcut and profiles keep their existing selection rules.

Extend [0072](0072-resumable-model-downloads.md) with an explicit verification signal from the installer. Keep the existing fractional progress API. ModelLibrary owns each attempt and only confirms success after the installer returns and a fresh inventory finds the model. Keep this feedback inside Settings.

Derive folder usage from the catalog sizes of installed models and the bytes of recognized partial downloads. Count each partial once. Show unavailable or incomplete inventories explicitly. Keep Apple-managed assets separate.

When a volume containing the selected folder mounts or unmounts, Settings requests the same inventory refresh as app activation. Match whole path components. Preserve the [first external drive check](0033-first-volume-check.md) by ignoring notifications while the initial check is pending.

## Consequences

Downloading a second model leaves dictation and Clean preferences intact. All screens rely on the same inventory and transfer rules. The breakdown measures known model files, excludes unrelated disk usage and needs no second folder scan. No additional storage format or runtime UI dependency is required.
