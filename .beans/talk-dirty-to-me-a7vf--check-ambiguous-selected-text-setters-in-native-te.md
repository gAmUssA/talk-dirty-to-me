---
# talk-dirty-to-me-a7vf
title: Check ambiguous selected-text setters in native text views
status: todo
type: bug
priority: low
created_at: 2026-12-23T00:09:03Z
updated_at: 2026-12-23T00:09:23Z
---

A disposable NSTextView with isEditable set to false and a custom setAccessibilitySelectedText override advertised a writable selection and a nonsettable value. A write to an already-visible caret returned success without changing text. Confirmation correctly offered manual recovery and never retried. A standard read-only view was rejected. The missing-range case is covered by [ADR 0069](../docs/adr/0069-editor-readiness.md).

- [ ] Compare ordinary read-only, rich-text and selection-only native editors using throwaway documents.
- [ ] Determine if a reliable public signal can distinguish these before writing without rejecting an editor that only supports replacing the selection.
- [ ] Retain Copy and single-write confirmation. Never read the field contents to classify a destination.

A second private fixture deliberately implemented only selected-text replacement. It exposed the same enabled, editable, range and write metadata as the read-only subclass. With a visible caret, one accepted text and the other required manual confirmation. Without the range, neither received a write. Requiring a writable whole value for all native editors would introduce false negatives.
