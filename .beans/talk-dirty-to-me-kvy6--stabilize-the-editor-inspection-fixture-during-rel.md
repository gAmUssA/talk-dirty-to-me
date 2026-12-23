---
# talk-dirty-to-me-kvy6
title: Stabilize the editor inspection fixture during release checks
status: completed
type: bug
priority: normal
created_at: 2026-12-23T21:45:17Z
updated_at: 2026-12-23T21:49:31Z
---

The extra local release check for 0.3.0 reproduced the owner-name race from [[talk-dirty-to-me-78ts]] in initialReportsAndDeliveryPlansRequireOneRealCaret. Keep the release archive and production delivery unchanged.

- [x] Diagnose the mismatch between the report and the paste plan.
- [x] Resolve the SwiftPM fixture owner before inspection and check both consumers against that owner.
- [x] Run the isolated fixture across cold launches and the complete core suite.

On 88f58e6, make test bench DISTRIBUTION=stable failed at EditorInspectionTests.swift:125. The expected paste name was nil and the observed paste name was swiftpm-testing-helper. One out of 197 core tests failed. The unmodified rerun passed all 197 core and 96 stable native tests. Both readings chose paste. Inspection and the plan look up the optional display name at different times, while delivery uses the captured PID, element, selection and secure input checks.

Initializing LocalEditor.owner first passed 24 isolated launches, then failed on the third full run. AppKit knew the helper’s current name but the PID lookup returned nil. The synthetic samples now use an unassigned process ID and explicitly require the owner lookup to fail. This keeps the display name stable for both readings. NativeEditorTests still exercises a named owner for insertion and terminal paste.

## Summary of Changes

The late-caret fixture now checks an explicitly unnamed process for paste, copy and direct insertion. It requires both the diagnostic and the delivery plan to agree, consumes all prepared focus readings and retains the clipboard and event assertions. Actual AppKit controls still require the named owner in the native tests.

The targeted Swift test passed on 24 consecutive fresh launches. Ten consecutive `make core-test DISTRIBUTION=stable` runs each passed 197 tests with zero skips, including names on real fixture controls and the absent-name fallback. Strict Swift formatting and SwiftLint passed. This changes only test inputs and assertions. No runtime or architectural decision changed.
