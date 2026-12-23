# 0073. Measure recognition and confirmed insertion separately

## Status

accepted

## Date

2026-12-23

## Context

[Recognition time](0008-evaluation.md) omits delivery. A fast result can still miss a field, appear twice or land in the wrong place. Testing against the user's current app would expose private work. Noise tests can also reward a decoder that performs worse on human speech.

## Decision

Use two opt-in commands in DictationBench. The noise command writes deterministic variants of an existing corpus into a new private folder. Keep the clean references, ordering and source provenance. Reject clipping. Compare the same recordings in all conditions and report generated and human results separately.

The delivery command uses a preloaded clip and a warm recognizer. Start the clock at a simulated hold-to-talk release. Measure recognition, direct insertion and the full interval through confirmation. Exercise the production selection checks against two AppKit fields owned by the process. Both focus queries target that process. Require the window to be visible and the Accessibility identifier to match the local first responder. This lets a command-line run work while Terminal keeps keyboard focus. Disable paste and require a field switch to prevent all writes before running the trials. Check each result against both fields independently.

## Consequences

Only confirmed, exact, single insertions contribute to delivery latency. [Reports](../../Sources/DictationKit/STATE.md#benchmark-corpus) contain counts and durations. They omit words, audio and editor data. This requires an unlocked desktop and cannot estimate microphone shutdown, hardware shortcut delays or delivery into other apps. Keep [live validation](../VALIDATION.md) and human speech comparisons separate. These commands leave the app's decoder settings unchanged.
