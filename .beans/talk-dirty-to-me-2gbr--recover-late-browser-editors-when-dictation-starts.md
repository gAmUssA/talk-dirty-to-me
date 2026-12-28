---
# talk-dirty-to-me-2gbr
title: Recover late browser editors when dictation starts
status: completed
type: bug
priority: normal
created_at: 2026-12-28T06:55:48Z
updated_at: 2026-12-28T07:44:19Z
---

Improve destination readiness during actual dictation while keeping the original target, protected-field checks and manual Copy.

- [x] Map the capture and delivery contracts and reproduce the late-field miss.
- [x] Record the eligibility, timing and cancellation decision in an ADR.
- [x] Implement recovery in the recording path and exercise positive and negative tests.
- [x] Fix delivery in verified Brave web fields and document the host-specific rule.
- [x] Verify native behavior, change-of-focus safety and the full test suites.
- [x] Document the behavior and verification limits for users and maintainers.

## Boundaries and checks

- ForegroundEditor and BrowserCheck produce the live Accessibility readings. TextInsertionService.inspectWhenReady supplies a fresh, cancellable destination to DictationCoordinator.begin. Its separate diagnoseWhenReady returns a read-only report to Check Editor. Keep capture and the benchmark synchronous. Verify with targeted Swift Testing fixtures and make core-test.
- DictationCoordinator.bind is the sole app writer of the request in DictationOutput.start. It blocks unsafe destinations before microphone start. Practice stays local. Finish during preparation and Escape discard the pending request. Verify with make integration-test DISTRIBUTION=stable and isolated editor checks.
- Only TextInsertionService may write selected text or post a temporary paste through ClipboardLease. Delivery must revalidate the captured target. No later search, new paste permission or automatic retry. Check both success and refusal with a private pasteboard, then run make verify in an isolated copy.

## Reproduction

On the original implementation, `swift test -Xswiftc -warnings-as-errors --filter dictationCanBindAStableWebCaretBeforeRecordingStarts` failed (1 test, 4 assertions). In the controlled trace, capture returned Copy after one empty focus reading. The next two matching web-caret readings went unused. The same app already waits for focus in Check Editor.

## Decision

[ADR 0076](../docs/adr/0076-browser-dictation-readiness.md) supersedes 0070. Both Chrome and Brave kept the original window on a same-title tab switch. Both sent a group focus event followed by a different text area. The initial binding requires a single announced field and stable caret. A later delivery check can only recover the exact field and range already held by the request.

## Implementation

The recording shortcut waits only on an eligible empty browser window. A late web field must match the notification, remain stable through the caret check, and pass the existing protection and selection checks. The observer remains active until verification finishes. Delivery can only recover an existing destination and keeps the pre-paste check.

The 23 focused tests passed with warnings as errors. A further regression test reproduced a missing protection check after switching windows. The new window can block a manual recording without becoming the destination. `make lint lint-release` passed.

## Brave web fields

The readiness test found the editor in Brave. Four direct writes left both plain and rich test controls empty. A trial of the existing Chrome policy with a private pasteboard and simulated browser paste events confirmed four single insertions. A separate attempt lost focus and could not confirm delivery.

EditorProcess maps exact host identities. EditorFocus, Check Editor, recording and delivery consume that decision. TextInsertionService remains the only writer and uses the existing preference and clipboard lease. DictationSettings explains the supported hosts. Verify the bundle list, native fields and negative cases with the web editor tests, the hosted Privacy test and a disposable Brave profile. No change to preference defaults or storage.

## Brave verification

Both regression tests failed before the change. All 36 selected tests passed after it. Verified four single insertions in empty local Brave text areas and rich editors with the production host mapping. The probe intercepted the paste keystrokes and dispatched a DOM paste from a private fixture. The app confirmed the caret and restored the private board each time. The direct-write control left all four fields empty. ADR 0077 records the scope and clipboard tradeoff.

## Checks on macOS 27.0.1

- `make core-test` passed 213 tests. `make integration-test DISTRIBUTION=stable` passed 114 tests. Neither skipped any. Inspected the Privacy screenshot. `make lint lint-release` passed and the 16 site tests passed.
- Two regression tests caught a late conflicting focus event before clipboard preparation. Both passed with the deadline and post-caret checks in place.
- Two isolated AppKit processes passed 15 notification, 30 recording preparation and 33 delivery trials using real Accessibility links and signals, a supplied foreground owner and private pasteboard. No global shortcut, system paste or microphone was exercised.
- Disposable browser trials verified tab switches, app switches, cancellation, passwords and timeouts. Desktop activity interrupted some attempts. Six VS Code checks matched the temporary paste preference. Detailed limits are in docs/VALIDATION.md.

## Summary of Changes

Dictation now waits briefly for a verified late web caret before recording. It can recheck that same destination before delivery. Failed verification preserves manual Copy when safe and protected fields still block. Verified Brave web fields use the existing temporary paste setting. No default, microphone permission or stored setting changed.

Updated the app plan, README, validation steps and decision index, including its missing link to ADR 0075. Added ADRs 0076 and 0077 and a patch release fragment. Checked all 77 decisions against the index and 213 relative file links. The documented browser test filter passed all 17 tests.
