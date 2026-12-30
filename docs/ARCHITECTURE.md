# Dictation architecture

The [application plan](APP-PLAN.md) describes the product. The decisions below describe the implementation. [Local data contracts](../Sources/DictationKit/STATE.md) cover saved settings, optional history, model files and evaluation formats.

## A dictation session

1. The menu or registered shortcut starts a request. The coordinator snapshots its settings, presents the nonactivating panel and binds the destination. Practice uses a transient result in the focused guide. The editor detector checks system focus, the foreground app, control ancestry and selection. If the verified text box has yet to report its caret, [wait once and recheck the same box](adr/0069-editor-readiness.md). Spotlight can own the system focus while another editor stays active. Protected fields always block the session. With [Secure Input](adr/0062-secure-input-and-focused-controls.md) active, a verified standard control in a window is required. Otherwise an unresolved destination can use manual copy. [Check Editor](adr/0065-editor-diagnostics.md) uses the same inspection without recording or writing. The panel can preview and copy a report built from fixed categories. If a known browser reports only a window, [wait briefly for a web field](adr/0076-browser-dictation-readiness.md). Only a field verified for this request before microphone start can receive the result. A timed recheck during delivery can recover that same caret.
2. An authorized microphone feeds [one selected channel](adr/0071-microphone-channels.md) into an in-memory buffer for at most one minute. A separate input check collects levels without keeping audio. Finishing stops the input device. The app converts the samples to mono 16 kHz and checks the signal.
3. The selected recognizer returns text. Apple Speech uses the selected locale. MLX models can decode phrases around pauses. GigaAM Multilingual v2 keeps the same optional language hint throughout a recording. Both GigaAM-Dev models run without a hint. Beyond 25 seconds, any GigaAM model can start a fresh session at a pause. TinyASR returns the selected or detected language with the text. Ukrainian bypasses text model editing. One actor serializes speech recognition and local Qwen cleanup.
4. Verbatim returns the recognizer output. Natural applies local formatting. Clean can ask an eligible editor to approve specific deletions. A failure with no compatible editor preserves the original words. After successful Natural or Clean formatting, the optional [personal vocabulary](adr/0054-personal-vocabulary.md) applies exact spellings and explicit aliases.
5. The coordinator checks the request and destination again. Practice returns to the guide before the editor path. Direct replacement and optional paste both require the same app, window when exposed, control and original selection. A focused Spotlight field or a supported terminal pane can use paste with a consistently omitted range. Both require a window and a single line. Terminal panes and verified web fields in [Safari](adr/0063-safari-page-insertion.md), [Chrome](adr/0066-web-editor-paste.md) and [Brave](adr/0077-brave-web-fields.md) use temporary paste when enabled and offer Copy otherwise. The detector checks expected cursor movement when the target reports a caret. An inconclusive caret in the same terminal pane keeps **Copy Text** available without reopening the panel. See [ADR 0056](adr/0056-terminal-paste-feedback.md). Only paste uses a temporary clipboard lease. Ambiguous writes never trigger a second automatic attempt. A new request invalidates stale callbacks. An interrupted request preserves the previous pending result. The panel uses the captured app and delivery method during recording. See [ADR 0052](adr/0052-delivery-preview-and-pending-text.md).
6. The coordinator can attach a one-use History receipt at recording start. A confirmed delivery or a successful manual copy of pending text redeems it. Pause, clear and disable revoke outstanding receipts. The [history store](../Sources/DictationKit/STATE.md#dictation-history) serializes changes to one encrypted archive. History searches memory and copies only on request. A storage failure leaves editor delivery and manual copy available.

### App selection and delivery evidence

The coordinator resolves an [app profile](adr/0079-application-profiles.md) once, from the verified editor owner. After waiting for model inventory and microphone permission it checks the same field and selection again. Once recording starts, the library can [prepare the selected local speech model](adr/0080-prepare-speech-during-recording.md). The session passes its settings to recognition and formatting. Switching apps cannot retarget the result.

The [last dictation report](adr/0078-last-dictation-report.md) uses a delivery receipt and, for a posted paste, one later review of the caret and clipboard restoration. A prediction from Check Editor never counts as delivery evidence. A protected transition discards the report. The report holds no reference to the transcript or the History receipt.

## First launch

The launcher asks the preferences controller for a route before it shows the single settings window. Recovery for unreadable settings takes priority. The guide uses the same preferences, model inventory and consent controls as Settings. Its step, key rehearsal and practice result stay in memory. An unconfirmed external folder waits for an explicit inventory check on first use. Only Finish or Skip saves guide completion. Reopening the guide never resets the user's choices.

## Decision records

| Area | Current decisions |
| --- | --- |
| Setup and practice | [0031 First run](adr/0031-first-run-guide.md) · [0032 Practice destination](adr/0032-practice-destination.md) · [0033 External model check](adr/0033-first-volume-check.md) · [0055 Bilingual setup and profiles](adr/0055-manual-dictation-profiles.md) |
| Research tools | [0030 Isolated dictation trials](adr/0030-isolated-dictation-trials.md) · [0034 Script and spelling](adr/0034-script-and-spelling.md) |
| Application and packaging | [0001 Native menu bar](adr/0001-native-application.md) · [0002 Package and Xcode targets](adr/0002-build-and-modules.md) · [0015 Local signing](adr/0015-local-bundle.md) · [0026 Release entitlements](adr/0026-release-entitlements.md) |
| Distribution | [0041 Signed disk image](adr/0041-macos-distribution.md) · [0042 GitHub and Homebrew](adr/0042-release-and-cask.md) · [0048 Preview quarantine](adr/0048-preview-quarantine.md) |
| Stable releases | [0059 Stable identity and signing](adr/0059-stable-distribution.md) · [0060 Signed Sparkle updates](adr/0060-signed-updates.md) · [0061 Finder installation](adr/0061-finder-installation.md) · [0064 Build 44](adr/0064-local-signing-for-build-44.md) |
| Product site | [0043 Static project site on gamov.io](adr/0043-product-site.md) |
| Model chooser | [0075 Model selection and installation](adr/0075-model-library-presentation.md) |
| Session and controls | [0003 Request ownership](adr/0003-session-ownership.md) · [0009 Microphone](adr/0009-microphone-input.md) · [0071 Channel choice](adr/0071-microphone-channels.md) · [0023 Shortcut cancellation](adr/0023-hold-cancellation.md) · [0040 Dock and app switcher](adr/0040-dock-and-app-switcher.md) |
| Storage | [0005 Model location](adr/0005-model-storage.md) · [0007 Preferences](adr/0007-settings.md) · [0016 Access](adr/0016-model-folder-access.md) · [0018 Compatibility](adr/0018-record-compatibility.md) · [0072 Resumable downloads](adr/0072-resumable-model-downloads.md) |
| Model loading | [0004 Local inference](adr/0004-local-models.md) · [0020 Tokenizer validation](adr/0020-tokenizer-digest.md) · [0022 BF16 Parakeet](adr/0022-parakeet-bfloat16.md) · [0037 GigaAM Multilingual v2](adr/0037-static-gigaam-runtime.md) · [0067 GigaAM-Dev](adr/0067-gigaam-dev-models.md) · [0082 TinyASR pack and runtime](adr/0082-tinyasr-distribution.md) |
| Recognition and evaluation | [0008 Benchmarks](adr/0008-evaluation.md) · [0073 Delivery and noise](adr/0073-delivery-and-noise-benchmarks.md) · [0021 Languages](adr/0021-language-choice.md) · [0027 Sentence context](adr/0027-speech-context.md) · [0029 Signal checks](adr/0029-signal-check.md) · [0038 Long GigaAM recordings](adr/0038-gigaam-long-recordings.md) · [0083 TinyASR dictation](adr/0083-tinyasr-dictation.md) |
| Text | [0006 Processing](adr/0006-transcript-processing.md) · [0019 Edit approval](adr/0019-cleanup-approval.md) · [0024 Punctuation](adr/0024-dictation-punctuation.md) |
| Delivery | [0010 Focus](adr/0010-focus-and-insertion.md) · [0011 Clipboard lease](adr/0011-clipboard-lease.md) · [0025 Protection and confirmation](adr/0025-verify-delivery.md) · [0045 Typing access](adr/0045-typing-access.md) · [0049 Spotlight focus](adr/0049-spotlight-focus.md) · [0056 Terminal paste feedback](adr/0056-terminal-paste-feedback.md) · [0062 Secure Input](adr/0062-secure-input-and-focused-controls.md) · [0065 Editor reports](adr/0065-editor-diagnostics.md) · [0069 Editor readiness and confirmation](adr/0069-editor-readiness.md) · [0076 Browser focus during dictation](adr/0076-browser-dictation-readiness.md) |
| Web editors | [0063 Safari page insertion](adr/0063-safari-page-insertion.md) · [0066 Claude Desktop and Chrome](adr/0066-web-editor-paste.md) · [0068 Grok Bot and VS Code](adr/0068-grok-vscode-insertion.md) · [0074 ChatGPT](adr/0074-chatgpt-composer.md) · [0077 Brave](adr/0077-brave-web-fields.md) |
| Recovery | [0053 Copy Last](adr/0053-copy-last.md) · [0058 Encrypted local history](adr/0058-encrypted-dictation-history.md) |

## Proposals

[0054 Personal vocabulary](adr/0054-personal-vocabulary.md) adopts the [local spelling pass](VOCABULARY.md) from [0035](adr/0035-glossary-scope.md). Only the separate [decoder experiments](HEX-MEASUREMENTS.md#vocabulary-and-false-insertions) send a list of hints to a model.

[0047 iCloud sync](adr/0047-icloud-sync.md) considers sharing a curated word list or selected text between Macs. History stays on this Mac. The [application plan](APP-PLAN.md#what-to-test-next) tracks priorities.

## Earlier decisions

| Original | Superseding decision |
| --- | --- |
| [0012 Global shortcuts](adr/0012-shortcuts.md) | [0023 Escape while holding modifiers](adr/0023-hold-cancellation.md) |
| [0013 Menu and feedback](adr/0013-menu-and-feedback.md) | [0040 Dock and app switcher](adr/0040-dock-and-app-switcher.md) |
| [0014 Phrase boundaries](adr/0014-bilingual-decoding.md) | [0027 Sentence context](adr/0027-speech-context.md) |
| [0017 Generated tokenizer](adr/0017-generated-tokenizer.md) | [0020 Tokenizer digest](adr/0020-tokenizer-digest.md) |
| [0028 Selection and paste ownership](adr/0028-caret-and-paste-ownership.md) | [0050 Terminal paste](adr/0050-terminal-paste.md) |
| [0036 GigaAM framework](adr/0036-gigaam-multilingual.md) | [0037 Static GigaAM runtime](adr/0037-static-gigaam-runtime.md) |
| [0044 Editor focus](adr/0044-editor-focus.md) | [0049 Spotlight focus](adr/0049-spotlight-focus.md) |
| [0046 Local history](adr/0046-local-history.md) | [0058 Encrypted local history](adr/0058-encrypted-dictation-history.md) |
| [0050 Terminal paste](adr/0050-terminal-paste.md) | [0051 Terminal paste and split panes](adr/0051-rex-and-split-panes.md) |
| [0051 Terminal paste and split panes](adr/0051-rex-and-split-panes.md) | [0056 Terminal paste feedback](adr/0056-terminal-paste-feedback.md) |
| [0039 Transfer progress](adr/0039-model-transfer-progress.md) | [0072 Resumable downloads](adr/0072-resumable-model-downloads.md) |
| [0057 Editor confirmation](adr/0057-editor-confirmation.md) | [0069 Editor readiness and confirmation](adr/0069-editor-readiness.md) |
| [0070 Browser checks](adr/0070-browser-editor-checks.md) | [0076 Browser focus during dictation](adr/0076-browser-dictation-readiness.md) |
