---
# talk-dirty-to-me-yo3a
title: Exercise destination labels inside the mounted SwiftUI recording panel
status: completed
type: bug
priority: normal
created_at: 2026-12-15T09:26:29Z
updated_at: 2026-12-15T09:36:11Z
---

Four destination screenshots evaluated a SwiftUI subview before SwiftUI had installed its accessibility environment. Exercise the actual view and keep the focus and destination checks.

- [x] Reproduce the four invalid environment reads in the release integration test
- [x] Inspect actual panel captures and verify accessibility, owner label, countdown and keyboard focus
- [x] Verify the release suite has no invalid environment read and no skipped tests

The test passed its model assertions but logged four SwiftUI Environment<Bool> warnings on three full runs. It called the capsule’s opaque subview directly outside its body. That bypassed the view environment, including Reduce Motion. This came from the attachment fixture. The app installs RecordingCapsule as its hosting view’s root.

Checked the four real host attachments and the macOS accessibility tree in the test process. Rex · Paste read 0:17, Visual Studio Code · Insert read 0:49, Copy only showed 7s left and Practice showed 10s left. The checks cover both sides of the warning threshold, the full accessible clock text, the owner and the unchanged key window. No external editor or microphone was used.

## Summary of Changes

Captured the mounted recording panel so SwiftUI supplies the real view environment. Checked all four destinations, the key window and the accessible timer before and during the last ten seconds. Kept ADR 0052 and the signed app unchanged.

The isolated native suite and a full release run both passed all 55 native tests without the four environment warnings. The release run also passed 108 core tests and 67 packaging checks. No skipped tests or Swift compiler diagnostics. All 151 checked source and test inputs matched before and after the run.
