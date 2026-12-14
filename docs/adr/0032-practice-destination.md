# 0032. Keep practice dictation inside the setup guide

## Status

accepted

## Date

2026-12-14

## Context

Trying the configured speech and text models is useful before enabling Accessibility. An ordinary dictation captures the focused editor and may later offer a clipboard fallback. Both would be surprising during a rehearsal.

## Decision

Bind each practice request to an in-memory destination before starting audio. Use the existing session, microphone, shortcut handling, cancellation and recognition pipeline. The practice destination bypasses editor capture, Accessibility writes and the clipboard. Only the active request may populate the practice result.

The focused Practice step routes the registered shortcut to practice. On Controls, only events from the registered shortcut can light the keys and confirm the press and release sequence. The menu cannot simulate a successful shortcut test. This uses the existing Carbon handler without monitoring unrelated keys or opening the microphone. Other guide steps ignore new recording commands.

Leaving practice, losing window focus, closing the window or cancelling discards the practice request. Normal editor sessions and any earlier result waiting for manual copy keep their own destination.

## Consequences

People can test the speech model with microphone access alone. Recorded results stay transient. Labeled examples remain available without a model or permission. A successful rehearsal does not verify cross-app delivery. That still requires the [live checks](../VALIDATION.md).
