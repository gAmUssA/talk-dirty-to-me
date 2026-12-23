---
# talk-dirty-to-me-t0jo
title: Recover missed editor focus safely and compare ZvuKey dictation lessons
status: completed
type: bug
priority: high
created_at: 2026-12-22T23:19:13Z
updated_at: 2026-12-23T00:14:20Z
---

Investigate intermittent misses in editable text fields. Compare ZvuKey and similar dictation tools. Preserve secure-field blocking, target identity and Copy.

- [x] Compare the published ZvuKey implementation with macOS dictation tools and Apple APIs
- [x] Reproduce a concrete editor miss and cover the safety boundaries
- [x] Improve resolution without writing to an unverified destination
- [x] Replay both ZvuKey speech sets with installed Mac models offline
- [x] Document the decision, findings, and validation
- [x] Verify the regression and full build locally

## Investigation

ZvuKey at 8d17fcd checks the document, protection and cursor again before applying a correction. Its simulator language switches favor Multilingual v2, and the Russian review comparison favors small proposed edits with clean controls. Reuse the safety principle without reading other apps’ text. Keep model and cleanup defaults unchanged.

Tavily and a source check found on-demand renderer activation in Hex, a role read for Chrome in EnviousWispr, a focus delay in VoiceInk and bounded reads in OfflineMask. Test only confirmed same-target recovery. Do not infer success from a request to expose a renderer or replay any write.

## Reproduction

An isolated AppKit editor withheld its selection for 22 ms. The original inspector returned unavailable, then saw the unchanged field 95 ms later. A blind second lookup also accepted a different text box when focus changed within one window. A red regression test on the original delivery path observed zero writes, then passed with exactly one after the fix.

## Speech comparison

DictationBench replayed 96 synthetic clips on the Mac with five configurations, three times each, with outbound networking denied. Counts repeated exactly. Language-switch edits out of 176 words were 0 for Multilingual v2 with the English hint, 5 on Auto, 34 for Dev, 32 for 10K and 54 for Parakeet TDT v3. Only 12 of 25 technical words survived in Latin script even in the best two configurations. Keep the defaults and test real speakers before considering changes.

## Editor changes

Make a single cancellable check for a late caret in a verified window, revalidate it before writing and retain the original selection comparison. Recover one busy system query only with two positive owner links. Keep Secure Input, terminal and Spotlight safeguards. A custom read-only NSTextView exposed a selected-text setter, so the missing-range path now requires independent evidence of editability. A real AppKit host restricted to its own window passed all 12 fixture scenarios three times with a private pasteboard. The test injected the Secure Input state. The machine setting stayed untouched.

## Decision and results

ADR 0069 supersedes 0057. One explicit focus link from a wrapper’s window can identify its descendant. Missing, failed and conflicting replies stay distinct. The 140 ms stall reproduced the no-editor message with an existing cursor. A second process observed a real busy reply and recovered on the one retry in each of three runs. Six background cases passed three times using a pinned test PID. Check Editor now offers Check Again when the cursor is visible.

The ZvuKey comparison at docs/ZVUKEY.md adds Qwen, Whisper and MLX pause-splitting controls. Offline Mac Natural with ZvuKey’s proposed punctuation rules improved 3/12 exact sentences to 7/12 and preserved 199/199 controls. No new model or setting ships. The recipe reproduced both manifests exactly. Verified every score cell, 126 local link targets and ten pinned GitHub files.

## Summary of Changes

Implemented [ADR 0069](../docs/adr/0069-editor-readiness.md) for Check Editor, recording and delivery. Verified fallback to the window’s own focus link only within the reported container, rejected failed and mismatched links, recovered one busy read and waited once for an identified editor’s missing caret. Protected fields stay blocked. Cancellation and Copy never replay a write. The report now distinguishes an unidentified editor from a missing cursor.

`make lint lint-release`, `make integration-test dmg DISTRIBUTION=preview` and `make verify check-package check-release DISTRIBUTION=stable` passed with 173 core, 85 preview, 87 stable and 187 distribution checks. The 54 isolated live fixture cases passed, including three real transport timeouts. A personal editor and the global shortcut were not used for the fix. The [ZvuKey study](../docs/ZVUKEY.md) records the synthetic speech results and the local punctuation experiment. Follow-ups are talk-dirty-to-me-a7vf for ambiguous native setters and talk-dirty-to-me-kp9v for proposed Russian review.

## Spelling comparison

- [x] Record the same-output comparison between Mac Vocabulary and ZvuKey developer terms

Compared three GigaAM engines on 24 technical recordings each. Natural, Mac Vocabulary and the ZvuKey developer pass retained 12, 13 and 14 Latin terms respectively for 10K. No changes on 199 clean controls, but both spelling passes changed two of three ordinary dockworker sentences. Documented the single-alias sensitivity check and kept this research separate from the editor behavior.
