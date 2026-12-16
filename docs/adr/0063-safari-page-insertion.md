# 0063. Use temporary paste in verified Safari page fields

## Status

accepted

## Date

2026-12-16

## Context

In an isolated WebKit view, Accessibility reported a writable selection. A second process received success when replacing it, yet the page and caret stayed unchanged. This happened at an empty caret and over selected text. WebKit's [Mac wrapper](https://github.com/WebKit/WebKit/blob/d74b7245059611119b88dbf87c97fbdc95d6b63c/Source/WebCore/accessibility/mac/WebAccessibilityObjectWrapperMac.mm#L3321) passes replacement to a [setter with an empty default implementation](https://github.com/WebKit/WebKit/blob/d74b7245059611119b88dbf87c97fbdc95d6b63c/Source/WebCore/accessibility/AccessibilityObject.h#L584). A second automatic write after ambiguous success could duplicate a phrase.

## Decision

Extend [0010](0010-focus-and-insertion.md) and [0062](0062-secure-input-and-focused-controls.md). For `com.apple.Safari`, a standard text control inside an `AXWebArea` needs a window, a single selection and positive editing evidence beyond the selected-text setter. Use the [local clipboard lease](0011-clipboard-lease.md) when temporary paste is enabled. Otherwise offer Copy. Decide before writing so Check Editor, the recording panel and delivery agree.

Keep the same protection and focus checks before posting. Never retry a write or inspect the page text. Native Safari controls and other hosts retain their existing delivery rules.

## Consequences

Safari webpage insertion requires temporary paste and a clipboard that can be preserved safely. A page can style pasted text or adjust its spacing. Confirmation still requires the expected caret movement. The adapter covers the Safari app on macOS. Other WebKit hosts need separate evidence.
