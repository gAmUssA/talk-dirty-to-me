# Validate a local Mac build

Use [the build instructions](../README.md) and run `make verify` with the Mac unlocked. The native editor tests need a window that can take keyboard focus. The benchmarks and performance scope are in [BENCHMARKS.md](BENCHMARKS.md). Keep recordings, transcripts, screenshots of real documents and private clipboard data outside the checkout.

## TinyASR on 2026-12-30

The [language comparison](BENCHMARKS.md#tinyasr) covers the Release benchmark. We also ran a disposable Mac test app with network and microphone access blocked. A private pasteboard and a text view in the same process stood in for the destination. The test used simulated focus metadata and the actual recording controls. These checks do not establish compatibility with a particular version of another app.

| Check | Observed result |
| --- | --- |
| Select an English, Russian or Ukrainian example, then choose TinyASR | The example left settings untouched. The button selected the model and language without starting a download. The mixed example kept GigaAM. |
| Interrupt the voice detector, then corrupt the language detector | The second file resumed at the saved offset. Only the failed third file needed a retry. |
| Play three [FLEURS clips](BENCHMARKS.md#keyboard-language-comparison) through channel two of a 48 kHz stereo buffer in 14 scenarios | Every delivery matched a separate decode of the converted audio. Each editor received one insertion. The temporary clipboard and saved choices were restored. |
| Change the keyboard hint on the bar or in the menu, change it after stopping, and use an assigned profile | Only changes before stopping affected transcription. Auto recognized Ukrainian and Clean preserved it with Natural formatting. |
| Repeat Ukrainian speech for 60 seconds, cancel during recognition and retry | The complete minute returned 102 words. Each of three cancellations allowed an immediate retry. Ten additional requests interleaved with five unloads matched the reference. |
| Switch to GigaAM and back, remove TinyASR, change a byte in each archive in turn and repair it | The removed model could no longer be used. All three same-length changes failed verification. Repair restored the original transcript. GigaAM still passed verification. |

The input conversion matters for exact comparisons. The English example had three word errors in the original 16 kHz file and four after conversion to 48 kHz and back. The Russian and Ukrainian examples matched their references on both paths.

Two first-presentation checks also ran with a 624-point visible screen width. AppKit initially constrained a newly presented window to that width. Presenting the window before setting the capture size preserved both 725 × 550 and 790 × 610. A private AppKit fixture reproduced the original failure and verified both target sizes. The production window and the size assertions are unchanged.

## App assignments and the last delivery

### Local checks on 2026-12-29

We used prerecorded clips with the microphone off on macOS 27.0.1. The general clipboard stayed outside these tests.

| Check | Observed result |
| --- | --- |
| `DictationBench delivery gigaam /path/to/tech.json` with the [384 generated prompts](PROFILE-ACCURACY.md#what-an-explicit-spelling-can-fix) | The real recognizer and the benchmark’s own AppKit editors confirmed 384 insertions. Zero misses, duplicates, unconfirmed writes or wrong targets. The changed-field control blocked delivery. |
| Chrome 159 and Brave 155 in disposable profiles, VS Code 1.151.1 in a scratch text file, Rex 1.0.2 in a temporary tab | The live focused field resolved to the expected app and profile. The probe intercepted one Command-V pair per app before posting to the OS. The private clipboard returned to its previous value. With no caret change, the web checks reported unconfirmed paste and Rex reported check paste. |
| ChatGPT 26.1218.102019 | Read-only focus metadata identified the web editor and its owner while the app was active. The background check had no verified field. Claude had no open window for the foreground check. |
| Twelve isolated paste cases using all six apps’ editor rules | Each sent one Command-V pair to a private AppKit receiver and inserted the expected phrase once. Six restored the test clipboard. Six preserved a newer copy. A changed window, disabled paste and a protected ancestor prevented posting. |
| 48 prerecorded coordinator checks in a disposable build | An adapter supplied an app identifier and an audio file for each case. The real model, coordinator and private AppKit receiver exercised eight outcomes per editor configuration. The report matched the effective model and delivery. Pending Copy stayed separate from confirmed text. |
| Two blank AppKit text areas with the same selection in one window | The new preparation check and the delivery check both rejected the second field. Both fields stayed empty. Moving the caret and changing Secure Input also failed the preparation checks. |
| Settings, Overview and waveform menu | The native tests changed a profile assignment, paused, resumed and removed it, reviewed and cleared a report, and checked explicit copy against the preview. The fixtures use disposable preferences and a named pasteboard. |

The coordinator checks covered a restored clipboard, a newer copy, an unchanged caret, a window switch, protection before delivery, protection after posting, clearing during paste and disabled paste. They used GigaAM-Dev 10K with Verbatim for VS Code and Rex and GigaAM Multilingual v2 with the English hint and Natural for the other four. A protected transition left no report or new recovery text. Clearing the report during paste kept the confirmed result available to Copy Last.

A separate two-field Chrome run stopped when desktop input changed during the check. The native two-field test covers the same-selection case in AppKit. These checks leave actual microphone capture, general clipboard restoration and end-to-end writes in the six third-party apps for a consented session.

### First phrase after a change of model

[ADR 0080](adr/0080-prepare-speech-during-recording.md) lets the app load the selected speech model during recording. A disposable Release build alternated GigaAM Multilingual v2 with the English hint and Natural, and GigaAM-Dev 10K with Verbatim. The test used 24 [generated clips](PROFILE-ACCURACY.md#what-an-explicit-spelling-can-fix) from six English voices in a Russian context. Each switch had an immediate repeat with the same file.

The harness allowed 0, 180 or 750 ms between entering the recording state and finishing it. The actual files were 1.86 to 2.93 seconds long. In the control, loading started at recognition. Both paths ran in the same binary with the same delay and the same files. Times below cover recognition and formatting after reading the file. They exclude capture, file reading and delivery.

| Simulated time before release | Model | Normal median | Early median | Normal p95 | Early p95 |
| --- | --- | ---: | ---: | ---: | ---: |
| 0 ms | Multilingual v2 | 711 ms | 712 ms | 967 ms | 1056 ms |
| 0 ms | Dev 10K | 222 ms | 227 ms | 289 ms | 306 ms |
| 180 ms | Multilingual v2 | 917 ms | 616 ms | 1941 ms | 1335 ms |
| 180 ms | Dev 10K | 264 ms | 46 ms | 383 ms | 165 ms |
| 750 ms | Multilingual v2 | 787 ms | 58 ms | 1307 ms | 486 ms |
| 750 ms | Dev 10K | 235 ms | 24 ms | 332 ms | 35 ms |

Each timing summarizes 72 model switches over three rounds with the run order varied. The 95th percentile (p95) is the time by which 95% of requests finished. With a 750 ms lead, the three early-load medians ranged from 56 to 64 ms for Multilingual and 23 to 24 ms for Dev 10K. The slowest request in that group still took 1.63 seconds after release. The immediate release had no consistent advantage. These timings describe this M5 Max and external drive under varying load.

All 864 switches and 864 repeats agreed on the output of each model for each clip. Each of 18 runs also checked pausing automatic selection, returning to the default, and quitting during a load. The private clipboard and saved defaults stayed intact. The harness supplied the file picker responses. It sent no paste events to other apps.

### Channel selection and model choice

We fed a prerecorded phrase through the app’s capture buffer in 1,024-frame packets at 48 kHz. The first channel carried silence. The second carried the phrase. The harness checked every selected sample before conversion to 16 kHz. It used a disposable copy of the installed models, disabled outgoing network connections and kept temporary paste off.

We tried each of the seven open speech models twice with the macOS 27 read-only buffer, twice with the older buffer API and twice with early loading off. Each model returned identical text across its six runs. All 42 reports identified the assigned model and the reason for Copy. This checks routing and consistency on one phrase. It does not measure accuracy or exercise a hardware microphone.

In a separate run we cancelled each model during preparation and supplied a late result from the cancelled request. All seven cancellations left no report or pending text. We switched to another profile immediately after each cancellation. The next 14 recognitions, one pair per model, matched the earlier results.

### Repeat on a test Mac

1. Run `swift test -Xswiftc -warnings-as-errors --filter 'assignedEditor|appProfile|invalidAppProfile|deliveryReceipt|restorationFailureNever|secureTransitionAfter'`, then `make integration-test`. A protected transition must never offer the discarded phrase for copying.
2. Save two profiles with different styles and installed models. Assign one to a scratch editor using **Assign App…**. Verify the profile on the recording panel and the model in **Last Dictation Report…**. Unassigned editors and Practice should use the default. A missing assigned model should stop before recording.
3. In the waveform menu, choose a saved profile manually. Check that automatic selection pauses. Resume it and restart the app. Remove one profile and confirm only its assignments disappear. Before returning to 0.4.1, [clear the assignments and incompatible model and language choices](../README.md#a-profile-for-each-app).
4. In a disposable field, compare **Check Editor** before recording with **Last Dictation Report…** after delivery. Try a changed selection, a paste with a newer copy and a paste with no measurable caret. Verify the attempted method and reason. Never replay an uncertain write.
5. Inspect the report in Overview before copying it. Verify that its text contains no dictation, app name, profile name, field values, paths or clipboard data. **Clear Report** must leave pending text, Copy Last and History alone. Verify that Practice creates no report and quitting clears it.

## ChatGPT Mac composer

1. Run `swift test -Xswiftc -warnings-as-errors --filter 'chatGPT|embeddedWebEditor|embeddedEditor|webDelivery|webPasteRequires'`. The fixtures cover both observed depths, the 64-parent limit, protected ancestors, incomplete paths, changed focus and clipboard recovery.
2. In a disposable test session, turn on **Privacy → Allow temporary paste**. Focus the empty message box in the main ChatGPT Mac window. Choose **Check Editor** in the waveform menu. Expect **Temporary paste** and **ChatGPT · Web editor**. Leave the draft untouched.
3. Turn temporary paste off, return to the same field and repeat. Expect **Copy only** with **Temporary paste is off**. Both checks must leave the draft and clipboard unchanged. Restore the original preference.

On macOS 27.0.1, ChatGPT 26.1215.61830 exposed the window 33 or 35 parents above the focused text area. A read-only comparison on the same 33-parent field reproduced **Editor details unavailable** with 0.3.0 and selected **Temporary paste** with [ADR 0074](adr/0074-chatgpt-composer.md). Both the system and app reported the same field. A standalone probe needed `NSApplication.shared` initialized before querying system focus.

We tested writes only in a disposable offline Chromium editor with matching roles, classes and depths. A direct selected-text write reported success but left the box empty. Six trials using a private pasteboard and simulated browser paste events each produced one insertion, confirmed the caret and restored the test pasteboard. This leaves delivery through the system clipboard into ChatGPT itself untested.

## Browser focus during dictation

1. Run `swift test -Xswiftc -warnings-as-errors --filter 'browser|Browser|dictationCanBind'`. The [recording and delivery fixtures](../Tests/DictationKitTests/BrowserDictationTests.swift) simulate a browser that initially reports only a window. Verify the [shortcut](adr/0076-browser-dictation-readiness.md) accepts one matching focus notification and a stable caret. A timer alone must leave a new recording on Copy.
2. Launch the local build. In disposable Chrome and Brave profiles, open two tabs with the same title and empty text areas. Put the cursor in the first one. With temporary paste enabled, press the shortcut and wait for the recording cue. Dictate a harmless phrase. Expect one copy of the phrase in the original field. With temporary paste disabled, expect **Copy** and no insertion.
3. Repeat while switching tabs, switching apps or selecting text during preparation or recognition. Neither field should receive a write. An unavailable editor should leave **Copy** when safe. A protected field must block recording. If you release a held shortcut or press Escape during preparation, the microphone must stay off.
4. Repeat in a fresh VS Code profile with an empty scratch file. Only the main code editor should qualify for web paste. Check the original clipboard after each paste. A newer copy must survive.

### Local checks on 2026-12-28

On macOS 27.0.1, two background AppKit processes exercised the live Accessibility observer. All 15 notification checks, 30 recording preparation checks and 33 delivery checks passed. The fixture supplied the foreground process, system focus, Secure Input state and user input counts.

The test window initially exposed no focused control. Its web text area with a single caret became ready in 64–66 ms after preparation started. A missing, app-only or repeated focus notification kept the recording on Copy. So did a window change, selected text or a read-only control. A password field blocked recording. During delivery, a timed recheck could recover the original caret. Moving it after clipboard preparation stopped the paste and restored the private pasteboard.

Disposable offline Chrome 159 and Brave 155 profiles supplied real focus events and editor metadata. We simulated the initial missing control. Switching between same-title tabs or changing apps stopped automatic delivery. Several trials lost foreground focus and stopped. In a separate VS Code 1.151.1 profile, the main editor reported the expected Paste or Copy plan on all six checks. The file stayed empty.

Four direct writes left plain and rich Brave fields empty. After [changing the Brave rule](adr/0077-brave-web-fields.md), four trials each inserted the sample once and restored the private pasteboard. The probe intercepted the paste keystrokes and simulated the page’s paste event. Live microphone input, the physical shortcut and Command-V through the system clipboard remain manual checks.

## Browser readiness, input channels and interrupted downloads

The tests below cover ideas from [Skyfall's focus observer](https://github.com/PycKamil/skyfall/blob/926fe972dab926783cc3f13ca1032b00e2bbbba0/swift/Sources/SkyfallCore/TreeFreshness.swift#L171-L190), [microphone monitor](https://github.com/PycKamil/skyfall/blob/926fe972dab926783cc3f13ca1032b00e2bbbba0/swift/Sources/SkyfallApp/VoiceHealth.swift#L24-L37) and [download manager](https://github.com/PycKamil/skyfall/blob/926fe972dab926783cc3f13ca1032b00e2bbbba0/swift/Sources/SkyfallOnboarding/DownloadManager.swift#L194-L247). Each change uses the Mac app’s existing permission and storage boundaries.

1. Use a disposable browser profile. Check a text area, rich editor, address bar, read-only field and password field after launch and again with the page loaded. Where available, repeat in Chrome, Brave, Edge and Arc. Use a second tab and a slow page to test a field that appears late. **Check Editor** can wait up to 300 ms for a focus event when a known browser exposes only an empty window. Verify a fresh result, no write and no clipboard change. Switch windows or apps during the wait and confirm it stops. A recording that started on Copy must never insert into a later field.
2. With permission, connect an interface with at least two channels. Use **Settings → Dictation → Check Input…**. Feed distinct sources to both inputs. Choose the quieter channel, close the check, relaunch and verify that only the chosen source reaches **Practice**. Repeat through **System default**. Change the default device and verify it has its own choice. Disconnecting a device or losing its stream should end capture and explain what changed.
3. Send exact digital zeros for three seconds on the selected channel while the other one is active. Confirm the warning names the device and channel. Resume the signal and verify the warning clears. A quiet room can still yield nonzero samples. Confirm the ten-second check releases the microphone when dismissed, when the app loses focus and before starting a recording.
4. Follow the [download checks](#models-fallback-and-privacy) in a disposable folder. A paused model must survive quit and remain unavailable to speech engines. Compare the remaining size in Setup with the saved bytes in Storage. Confirm **Discard…** can be cancelled and removes only the selected partial after confirmation. Test the old-revision, wrong-volume, bad range, disk-space and checksum failures using [isolated fixtures](../Tests/DictationKitTests/PartialDownloadTests.swift).
5. Repeat the [offline benchmarks](BENCHMARKS.md#background-noise-and-delivery). The delivery window should cover both fields, reject the field switch and return only aggregate measurements. Treat any duplicate or wrong target as a failure. If the desktop locks, unlock it and start a fresh run. A locked session can report the application itself for every focus query even with Accessibility granted.

### Local checks on 2026-12-23

- Isolated AppKit hosts sent focus and window notifications to the [observer](../Sources/DictationKit/BrowserCheck.swift). A focus change allowed one reread. Changing the window or cancelling stopped the check. With no signal the timer allowed one reread after 303–322 ms in the same process and 311–319 ms across processes. The same-process fixture also sent an activation notification, which stopped the check. All 15 same-process and 12 cross-process outcomes matched. These tests sent controlled events. They do not establish live browser compatibility.
- In a disposable, offline Chrome profile the first tab’s toolbar kept system focus despite the page reporting a caret. In a new tab with browser focus emulation disabled, a text area, rich field and plain input offered temporary paste. The password field blocked. A read-only control and a button did not qualify for insertion. A later run reported the read-only control explicitly. The probe checked the Chrome process before and after each reading, used a private pasteboard and sent no text. Two repeat attempts stopped on foreground changes. These live fields were available immediately. The delayed-field and cancellation cases used controlled fixtures. Brave, Edge and Arc remain unverified on live windows.
- A hosted Settings window showed three simulated channel levels. Pressing channel 2 persisted that choice for only the test device. Selecting 1 restored the default. The tap tests used distinct PCM samples, a stalled stream, digital silence and a changed input layout. The device identity check used Core Audio without opening a recording.
- A real HTTPS transfer paused after 21,023,837 bytes on an external test volume. A second process found the same partial and finished the 255,076,352-byte GigaAM-Dev file. Both the installer and an independent read of the installed file checked its digest. A separate hosted Storage test confirmed that a damaged sibling stayed untouched when the valid partial was discarded.

## Late editor focus

On 2026-12-22, a separate AppKit fixture reproduced two misses on the original build. When a text view withheld its selection for 22 ms, the first check failed and another 95 ms later succeeded. A 140 ms stall also lost the first focus query. Switching to a second field in the same window showed why a blind second lookup was unsafe. Isolated Chrome and VS Code profiles exposed their test editors on the original build. The missed-cursor case was reproduced in the fixture.

With the [new inspection](adr/0069-editor-readiness.md), three local runs of 12 cases each passed in a standalone AppKit host restricted to its own controls. The late field became ready, an ordinary field completed immediately, and a late cursor before delivery allowed exactly one write. A different field, password control, new selection, missing range, cancellation, contradictory editability and changes in Secure Input all stopped automatic delivery. The host used its own pasteboard and injected the Secure Input states. The machine’s Secure Input setting remained untouched.

We also ran six cases three times across two test processes. A background app hosted the fields. The caller queried that app’s Accessibility element with its PID pinned, substituting the fixture for the system-wide focus source. The busy case produced a real `AXError.cannotComplete` followed by two successful focus reads. Ready and late fields resolved, the permanently missing range and switched field stayed unavailable, and the password field blocked. These tests did not exercise a personal app or a real global hotkey.

1. Run `make core-test`. [Editor inspection](../Tests/DictationKitTests/EditorInspectionTests.swift) exercises the NSTextView setter, delayed range, cancellation and staged paste. [Foreground checks](../Tests/DictationKitTests/ForegroundEditorTests.swift) cover busy replies, window links through verified containers, failed queries, mismatched links and a changed owner. Confirm that only the initial busy read gets one retry.
2. For a live check, open two disposable text boxes in one window. Focus the first and immediately run **Check Editor**. The report should describe that field or give a reason it cannot be used. Neither box nor the clipboard should change.
3. Dictate a short phrase with the cursor in the first box. Confirm exactly one insertion. Repeat and switch boxes during recognition. Both should remain unchanged and Copy should be available when safe.
4. Repeat with a password field and a read-only control. Verify the password block and that no automatic paste occurs. Press Escape during preparation and check that recording never starts. Keep Secure Input enabled if another application needs it.

## Stable 0.5.0

[Build 107](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.5.0) shipped from [`e34ba06`](https://github.com/gAmUssA/talk-dirty-to-me/commit/e34ba06ad06720758bb0e4540fe50ea9032bd477). All four jobs in [release run 107](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770/job/163173324371) | 253 core, 143 preview, 148 stable and 187 distribution checks passed. The signed app retained the tested executable UUID and matched the projected Info.plist. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770/job/163183980013) | Apple accepted the app and DMG separately. Both stapled tickets validated. Gatekeeper accepted both files. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/TalkDirtyToMe-0.5.0-arm64.dmg) | 27,521,856 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/TalkDirtyToMe-0.5.0-arm64.dmg.sha256) `5d5a826905f3d9abee4702e0ff49d0f19aeadfcd148763b96c5dfb78db792b3e`. The public download matched the signed artifact byte for byte. The guide’s checksum command accepted the original and rejected a modified copy and a missing file in Bash and Zsh. |
| [Publication](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770/job/163576722568) | The release notes matched the five fragments assembled before tagging. The [versioned feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/appcast.xml) matched the [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) at publication. The pinned key verified the feed and DMG signatures. The release tool rejected 107 and 106 as subsequent build numbers. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/21) | The cask matched the version, URL and SHA-256 of the public DMG. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770/job/163577750657) installed it and verified the app, entitlements, update settings and ticket. |

With isolated preferences, the Sparkle frameworks and settings from builds 54, 59, 64, 69, 77, 82, 89 and 94 found build 107. Build 107 reported itself current and rejected the feed with a different public key. These checks covered update discovery without installing an update.

The Release benchmark from [the What’s New change](https://github.com/gAmUssA/talk-dirty-to-me/pull/48) repeated the [TinyASR comparison](BENCHMARKS.md#tinyasr) with microphone and outbound network access blocked. The catalog checksums matched all three model files. The 2,172 FLEURS clips ran once with a matching hint and once with automatic detection. All 4,344 transcriptions used TinyASR and all six word error totals matched.

We tested both native menus with the projected update settings for build 107, then repeated the checks with the Info.plist from the public DMG. The harness used isolated preferences and captured the destination locally. Neither menu opened a browser on launch. Both targeted the 0.5.0 tag on request. A stale click during recording did nothing. A failed handoff displayed the URL for a manual retry. An anonymous request to that URL returned the release notes and links to the Mac guide and TinyASR results.

For the [downgrade instructions](../README.md#a-profile-for-each-app), we built the settings reader from both 0.4.1 and the release candidate. The new reader preserved a fixture with a microphone channel and a saved profile. The older reader rejected seven records with unsupported settings without rewriting them. Clearing the assignments, incompatible profiles and saved language override restored the original settings in four cases covering Ukrainian and Follow Keyboard Layout with TinyASR and Whisper.

## Stable 0.4.1

[Build 94](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.4.1) shipped from [`1ffd8c2`](https://github.com/gAmUssA/talk-dirty-to-me/commit/1ffd8c2dac6f9f51ffb21ebd3352b72659cc44de). All four jobs in [release run 94](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161851844421) | 213 core, 112 preview, 114 stable and 187 distribution checks passed. The signed app kept the tested executable UUID. Its Info.plist matched the settings projected from the archive. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161874267807) | Apple accepted the app and DMG separately. Both stapled tickets validated. Gatekeeper accepted both files and the mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.1/TalkDirtyToMe-0.4.1-arm64.dmg) | 26,840,157 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.1/TalkDirtyToMe-0.4.1-arm64.dmg.sha256) `6b56eb034b048990abd5469d3d8d7b4186a99d0a021fab6ccbdfd9ed5877a1e2`. The public download matched the signed artifact byte for byte. The guide’s checksum command accepted that file and rejected a modified copy and a missing file. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.1/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified both the feed and DMG signatures. The release tool rejected build numbers 94 and 93 for a subsequent release. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/20) | The cask matched the version, URL and SHA-256 of the public DMG. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161891113280) installed it and verified the app, entitlements, update settings and ticket. |

With isolated preferences, the Sparkle frameworks and settings from builds 54, 59, 64, 69, 77, 82 and 89 found build 94. Build 94 reported itself current and rejected the feed with a different public key. These checks covered update discovery without installing an update.

See [Browser focus during dictation](#browser-focus-during-dictation) for the editor checks, Brave paste trials and remaining manual tests.

## Stable 0.4.0

[Build 89](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.4.0) shipped from [`065b609`](https://github.com/gAmUssA/talk-dirty-to-me/commit/065b609fde779e8018da6b1621e2e8547921bcc4). All four jobs in [release run 89](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160438560233) | 202 core, 112 preview, 114 stable and 187 distribution checks passed. The signed app retained the tested executable UUID. Its Info.plist matched the signing configuration projected from the archive. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160448017083) | Apple accepted the app and DMG separately. Both stapled tickets validated and Gatekeeper accepted both files. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.0/TalkDirtyToMe-0.4.0-arm64.dmg) | 26,834,255 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.0/TalkDirtyToMe-0.4.0-arm64.dmg.sha256) `1ca9b06b3cd3ab32a38d593e17017d7ee309343f48994e3581209fa15a18ec03`. The anonymous download matched the notarized image byte for byte. The guide’s command accepted that file and rejected a modified copy. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.4.0/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified both the feed and DMG signatures. The release tool rejected reuse of build 89. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/19) | The merged cask matched the public URL, version and SHA-256. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160455693705) installed the public cask and verified the app, entitlements, update settings and ticket. |

Using the released Sparkle frameworks with isolated preferences, builds 54, 59, 64, 69, 77 and 82 found build 89. Build 89 reported itself current and rejected the feed with a different public key. These checks covered discovery without installing an update.

See [ChatGPT Mac composer](#chatgpt-mac-composer) for the live read-only check and isolated insertion tests. [ADR 0075](adr/0075-model-library-presentation.md) covers model selection, installation and storage.

## Stable 0.3.0

[Build 82](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.3.0) shipped from [`88f58e6`](https://github.com/gAmUssA/talk-dirty-to-me/commit/88f58e65f2153032114531e2adf9655c9c57cfd6). All four jobs in [release run 82](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/158915459982) | 197 core, 94 preview, 96 stable and 187 distribution checks passed. The signed app retained the tested executable UUID. Its full Info.plist matched the expected signing configuration. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/158939122066) | Apple accepted the app and the DMG separately. Both stapled tickets validated. Gatekeeper accepted both files. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.3.0/TalkDirtyToMe-0.3.0-arm64.dmg) | 26,729,739 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.3.0/TalkDirtyToMe-0.3.0-arm64.dmg.sha256) `6279782c8e65155b871d0c540ad8037889069bc7ab39f7a2a0334ea4d0a0c38b`. The anonymous download matched the notarized image byte for byte. The checksum command rejected a modified copy. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.3.0/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified the feed and DMG signatures. The release tool rejected reuse of build 82. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/18) | The cask matched the public URL, version and SHA-256. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/159027320867) installed the cask and verified the app, entitlements, update settings and ticket. |

Using the signed apps’ Sparkle frameworks with isolated preferences, builds 54, 59, 64, 69 and 77 found build 82. Build 82 reported itself current. A different public key caused Sparkle to reject the feed. These checks exercised discovery without installing an update.

See [the browser, input and download checks](#browser-readiness-input-channels-and-interrupted-downloads) for the local results and the remaining hardware tests.

## Stable 0.2.2

[Build 77](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.2.2) shipped from [`ed6be56`](https://github.com/gAmUssA/talk-dirty-to-me/commit/ed6be568a0299c653256758cae8ee622bc297836). All four jobs in [release run 77](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768/job/158228546316) | 173 core, 85 preview, 87 stable and 187 distribution checks passed. The public app retained the tested executable UUID and matched the expected Info.plist after signing. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768/job/158245176774) | Apple accepted the app and DMG separately. Both stapled tickets validated. Gatekeeper accepted both files. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.2/TalkDirtyToMe-0.2.2-arm64.dmg) | 26,571,892 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.2/TalkDirtyToMe-0.2.2-arm64.dmg.sha256) `69e6a6ab9d15490b1a5d777ae40a0c4f5fd117e36bf368fdcd9f2db0a4ca2a76`. The anonymous download matched the notarized artifact byte for byte. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.2/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified the feed and DMG signatures. The release tool rejected reuse of build 77. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/17) | The cask matched the published URL, version and SHA-256. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768/job/158248403881) installed the public cask and verified the app, entitlements, updater settings and ticket. |

Using the signed apps’ Sparkle frameworks and isolated preferences, builds 54, 59, 64 and 69 found build 77. Build 77 reported itself current. A separate check with a different public key rejected the feed. These checks tested discovery without installing an update.

To exercise [late editor focus](#late-editor-focus), try **Check Editor** as a text box opens. Dictate once without moving the cursor, then repeat and switch fields during recognition. Check both fields before using **Copy**.

## Stable 0.2.1

[Build 69](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.2.1) shipped from [`429a580`](https://github.com/gAmUssA/talk-dirty-to-me/commit/429a580c28fca9e56cdb8d229362db67cfc81369). All four jobs in the [protected release workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50513265512) passed.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50513265512/job/155862064634) | 157 core, 84 preview, 86 stable and 187 distribution checks passed. The public executable UUID matched the archive. The signed Info.plist matched the expected Sparkle configuration. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50513265512/job/155870713589) | Apple accepted the app and DMG separately. Both stapled tickets validated. Gatekeeper accepted both files and the mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.1/TalkDirtyToMe-0.2.1-arm64.dmg) | 26,560,326 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.1/TalkDirtyToMe-0.2.1-arm64.dmg.sha256) `f3634ac839393faaee4f173e25fb891587dee718fb98cf3aea91006ebf48c69e`. The public download matched the notarized artifact byte for byte. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.1/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified the feed and disk image signatures. The release tool rejected reuse of build 69. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/16) | The cask matched the release URL, version and SHA-256. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50513265512/job/155878856132) installed the public cask and verified the app, entitlements, updater settings and ticket. |

An isolated Sparkle check using the signed apps’ frameworks and settings offered build 69 to builds 54, 59 and 64. It reported 69 as current and rejected a different public key. This tested discovery without installing an update.

To repeat the [Grok Bot and VS Code checks](#check-grok-bot-and-visual-studio-code), enable **Privacy → Allow temporary paste**, place the cursor in an empty message or scratch file and choose **Check Editor**. **Planned delivery** describes the next attempt. Confirm that the words appear once after dictation.

## Stable 0.2.0

[Build 64](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.2.0) shipped from [`1b5df29`](https://github.com/gAmUssA/talk-dirty-to-me/commit/1b5df29788f884cd193fc4a2bf07ca719c20e2a1). All four jobs in the [protected release workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50410947213) passed on the first attempt.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50410947213/job/155536948005) | 153 core, 84 preview, 86 stable and 187 distribution checks passed. The public app matched the tested executable UUID and the expected Info.plist after Sparkle configuration. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50410947213/job/155546543353) | Apple accepted the app and DMG separately. Both stapled tickets validated. Gatekeeper accepted both files and the mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.0/TalkDirtyToMe-0.2.0-arm64.dmg) | 26,560,241 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.0/TalkDirtyToMe-0.2.0-arm64.dmg.sha256) `b5a89d97828dbcf87a8ed8ee9e0f70cae033985d7693262a37ee04d61d7a26f3`. The public DMG, checksum and feed matched the signed artifact byte for byte. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.0/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. The pinned key verified both signatures. The release tool rejected reuse of build 64. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/15) | The cask matched the public version, URL and SHA-256. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50410947213/job/155554447431) installed the cask and verified the signing team, entitlements, update settings and Apple ticket. |

An isolated Sparkle check used the frameworks and settings from the signed apps with fresh preferences. The live feed offered build 64 to builds 54 and 59, reported 64 as current and rejected an incorrect public key. This tested update discovery. For an in-place test, choose **Check for Updates…** in 0.1.3 on a test Mac and confirm the selected speech model, profiles and model folder after relaunch.

In a temporary model folder, `model-tool` installed both 255,076,352-byte files and rejected each when given the other model’s weights. Both models reproduced the [offline Milena example](GIGAAM-DEV.md#try-one-clip-on-all-three-models), including the missing conjunction. To test model selection separately, [try both downloads](#try-both-gigaam-dev-downloads).

## Stable 0.1.3

[Build 59](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.3) shipped from [`3a08190`](https://github.com/gAmUssA/talk-dirty-to-me/commit/3a081900a0276a915a8fdc26148790d6ca5eceb0). All four jobs in the [protected release workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995) passed on the first attempt.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995/job/154925628989) | 150 core, 81 preview, 83 stable and 187 distribution checks passed. The published executable UUID matched the tested archive. Only the Sparkle settings differed in the app’s Info.plist. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995/job/154941640073) | Apple accepted the app and DMG separately. Both passed stapled ticket and Gatekeeper checks. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.3/TalkDirtyToMe-0.1.3-arm64.dmg) | 26,547,024 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.3/TalkDirtyToMe-0.1.3-arm64.dmg.sha256) `a94c9938e11443fd270701f1e055bd3686490c42ef26f2326ae74abd81d3dbad`. The DMG, checksum and feed matched the signed artifact byte for byte. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.3/appcast.xml) | The [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed at publication. Both feed and DMG signatures verified with the app’s pinned key. The release tool rejected reuse of build 59. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/14) | The cask matched the public version, URL and digest. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995/job/155142559747) installed the cask and verified the app, update settings, entitlements, signing team and Apple ticket. |

An isolated Sparkle check used the framework and settings from the signed releases. Against the live feed, `checkForUpdateInformation` offered build 59 to build 54, reported build 59 as current and rejected a different public key. This checked update discovery only. For an in-place test, use **Check for Updates…** in 0.1.2 on a test Mac. After relaunch, verify the build number, model folder, permissions and dictation preferences.

To repeat the [Claude Desktop and Chrome checks](#check-claude-desktop-and-google-chrome), use an empty unsent chat and disposable web fields. In the expanded report, look for **Delivery · Temporary paste** when **Privacy → Allow temporary paste** is on.

## Stable 0.1.2

[Build 54](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.2) shipped from [`18bc313`](https://github.com/gAmUssA/talk-dirty-to-me/commit/18bc3136bf142e888f661a11d8fdd9412e97a642). All four jobs in the [protected release workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858) passed on the first attempt.

| Check | Result |
| --- | --- |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154051825787) | 147 core, 79 preview and 81 stable tests passed, along with 187 distribution checks including 46 for updates. The public app has the same executable UUID and bundle metadata as the tested app, apart from the Sparkle settings added before signing. |
| [Signing and notarization](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154064238041) | Apple accepted the app and DMG separately. Both stapled tickets passed validation. Gatekeeper accepted the DMG and the app inside it. The mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.2/TalkDirtyToMe-0.1.2-arm64.dmg) | 26,548,714 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.2/TalkDirtyToMe-0.1.2-arm64.dmg.sha256) `ce3e6f783c65fe1f413069e45512c26da3201ad3331d26752c5e792844c26df5`. The DMG, checksum and feed matched the signed artifact byte for byte. |
| [Signed feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.2/appcast.xml) | At publication the [live feed](https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml) matched the tagged feed. CryptoKit verified the feed and DMG signatures with the public key pinned in the app. The release tool rejected reuse of build 54. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/13) | The cask declares `auto_updates true` and matches the public URL, version and digest. A [clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154507251275) installed it and verified the app, update settings, entitlements, signing team and Apple ticket. |

An isolated test app used the shipped Sparkle 2.11.0 framework and the settings from the DMG. Against the live feed, `checkForUpdateInformation` reported build 54 as current, offered 54 to a simulated older build and rejected a different public key. Automatic checks and automatic downloads were off.

Versions 0.1.0 and 0.1.1 need a [one-time manual upgrade](../README.md#install-on-your-mac).

## Stable 0.1.1

[Build 49](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.1) shipped from [`b68dc70`](https://github.com/gAmUssA/talk-dirty-to-me/commit/b68dc70aca3f55a4e63baad96a05e46022c05487) through the [protected GitHub workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089). All four jobs passed on the first attempt.

| Check | Result |
| --- | --- |
| [Build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089/job/153856590310) | 147 core tests, 79 preview and 81 stable integration tests, and 182 distribution checks passed. The tested ZIP matched version 0.1.1 (49), `io.gamov.TalkDirtyToMe`, arm64 and macOS 15.0. |
| [Signing](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089/job/153877134409) | The runner imported the Developer ID identity after approval. Apple accepted the app and disk image separately. Both stapled tickets passed validation. Gatekeeper accepted the downloaded image and the mounted app passed `syspolicy_check distribution`. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.1/TalkDirtyToMe-0.1.1-arm64.dmg) | 26,548,365 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.1/TalkDirtyToMe-0.1.1-arm64.dmg.sha256) `e373a57a1e8841155aeae9bd484d4b3c489bbdba416edfaab38848839965e9dc`. Both public assets matched the signed artifact byte for byte. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/12) | The merged cask matched the public DMG and checksum. A [fresh Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089/job/153912885255) installed the public cask and verified the digest, app version, signing team, entitlements and Apple ticket. |

This build shipped without an active Sparkle feed. Use Homebrew or the DMG to upgrade. To check the diagnostics in a specific app, follow [Review an editor report](#review-an-editor-report).

## Stable 0.1.0

[Build 44](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0) runs on Apple silicon with macOS 15 or later. The stable app uses `io.gamov.TalkDirtyToMe`. Check typing and microphone access when switching from a preview.

| Check | Result |
| --- | --- |
| [Pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49762032393) and [main](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49771971371) | Both passed 140 core tests, 73 preview and 75 stable integration tests, and 182 release checks. |
| [Tested archive](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49772091168/job/153333179960) | The same tests passed at `40fdd2e`. The release workflow stopped during certificate import. [ADR 0064](adr/0064-local-signing-for-build-44.md) records local signing of that tested ZIP with SHA-256 `7711d5eba22dbb766db29424c123361b6604cdb070fc4e515c7c90141915ae95`. |
| Apple verification | Both Apple submissions returned Accepted and zero issues. Both stapled tickets passed validation. Gatekeeper accepted the disk image and an independent copy of the app. The CodeDirectory hashes of all 14 executable slices matched both Apple ticket records. |
| [Public disk image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.0/TalkDirtyToMe-0.1.0-arm64.dmg) | 26,503,254 bytes. [SHA-256](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.0/TalkDirtyToMe-0.1.0-arm64.dmg.sha256) `264dc66091783ffd856ff8cf801fcecd6bc2d030293852b5d5d817bad924c238`. The draft, public download and locally signed image matched byte for byte. All 94 files and symlinks matched after copying the public app out of the DMG. |
| [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/11) | Installed 0.1.0 (44) in isolated prefixes on the release Mac before and after merge. The public install started with an empty cache, added the tap automatically and verified the DMG checksum. All 94 app files and symlinks matched and Gatekeeper accepted the install. Hosted checks on the [pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49806671245) and [main](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49806955899) covered the preview cask only. |
| Editors | [Secure Input](adr/0062-secure-input-and-focused-controls.md) tests covered Rex, Safari, Telegram and Notes through simulated focus trees. The [WebKit exercise](#field-and-clipboard-checks) used real controls, a private pasteboard and an intercepted paste event. Live speech into each app still needs a separate trial. |

Use a newer DMG or Homebrew to upgrade. This build links Sparkle 2.11.0 with no active feed.

## Preview 8

[Preview 8](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.8) is version 0.1.0, build 8 for Apple silicon. It adds optional [encrypted History](adr/0058-encrypted-dictation-history.md) and checks nested editor focus before inserting.

| Check | Result |
| --- | --- |
| [Mac pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49686441201) and [merge](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49690574121) | Both passed 126 core tests, 73 native tests and 67 release checks. |
| [Public image](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.0-preview.8/TalkDirtyToMe-0.1.0-preview.8-arm64.dmg) | SHA-256 `7b5f897af252217943f42d2cc135983ef4fe9f4f62fdd4f61aec80ef5f69168c`. The disk image, app, Swift compatibility library and four resource bundles passed Apple Development signature checks. All 33 app files matched the signed build. Gatekeeper rejected both the unnotarized app and image on macOS 27.0.1. |
| [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49695183508) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49695332614) | Both installed the cask on clean Mac runners. The cached disk image and checksum from the merged run matched the public files byte for byte. The cask does not test Gatekeeper launch approval. |
| Settings | At the minimum 725 by 550 point window size, a bilingual search found a word near the end of a long phrase. Copy put the entire phrase on a private pasteboard. Command-F focused search. Escape cancelled deletion. Shortening retention removed an older phrase only after confirmation. |
| [Private Keychain](https://developer.apple.com/documentation/security/seckeychaincreate%28_%3A_%3A_%3A_%3A_%3A_%3A%29) | A local probe used the production store with a disposable file-based Keychain. A second process decrypted a synthetic phrase, matched an unaccented query, expired the phrase and removed the key. The default and search list were unchanged. The login Keychain and its consent prompts remain a separate check. |
| Capacity and restart | After 101 distinct 16 KiB test phrases, a new store restored the newest 100. Reducing retention to one hour deleted the oldest 99. The final entry expired at its exact deadline. |

### Check editor targeting

The [editor checks](adr/0057-editor-confirmation.md) use in-process AppKit controls and a private pasteboard. They exercise nested focus, conflicting windows and fields, secure ancestors, a delayed selection after a single write and a terminal redraw. A mounted recording panel and waveform menu check the spoken timer and the paste reminder.

1. In a blank VS Code or JetBrains document, use **Check Editor**. Check the app name and dictation method. Dictate a bilingual sentence. Expect one insertion. Switch to a different editor before finishing the next recording. Expect no write in either field and **Copy Text**.
2. Repeat the [field and clipboard checks](#field-and-clipboard-checks) with Spotlight over another editor, a wrapped line and a pane switch in each terminal. If the paste is uncertain, look for a reminder under **Copy Text**. Inspect the original destination before copying.
3. In a protected field, expect a blocked recording. With typing access disabled, expect a manual copy option. The automated fixtures do not grant permissions or exercise a live microphone.

### Check optional History

Use a disposable macOS account and synthetic phrases. The automated tests exercise real encryption, private files and pasteboards, a controlled clock and a test Keychain boundary. Check login Keychain access with the signed app in this separate account.

1. Start with **History** off. Dictate into a blank document. Reopen the app and confirm History still asks for consent. There should be no History archive or History key.
2. In **Settings → History**, choose **1 hour** and **Turn On History**. Allow access to the local History key if macOS asks. Dictate “Проверь pull request” into a blank document. Repeat with a second phrase using pending **Copy Text**. Each result should appear once. A cancelled recording, a Practice result and a paste that has no confirmation should add nothing.
3. Quit and reopen. In **History…**, press **⌘ F** and search for `PULL`. **Copy** should copy the complete phrase. It must leave the document unchanged. Confirm that the menu contains no dictated text.
4. Pause and relaunch. New dictation should still work without adding entries. Resume, delete one entry and verify that search no longer finds it. Put the Mac to sleep across the one-hour deadline. Check that expired text disappears on wake and remains gone after a relaunch.
5. Save two test phrases. Search for one and choose **Clear All**. Cancel once, then confirm. Both phrases should disappear and saving should stay on. **Turn Off** should remove the archive and its Keychain item. Check that the independent Copy Last option and clipboard are unchanged.

## Preview 7

[Preview 7](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.7) is version 0.1.0, build 7 for Apple silicon. In a live test of the previous build, the phrase appeared in Rex before Talk Dirty to Me showed an editor warning. The exact cursor range that Rex reported in that session is unknown.

The regression test reproduced three cases on the previous code. The caret moved backward, moved farther than expected or disappeared after a paste in the same pane. The fix keeps an uncertain phrase in **Copy Text** without reopening the panel. If focus moves after posting, check the original pane before pasting again. See [ADR 0056](adr/0056-terminal-paste-feedback.md).

| Check | Result |
| --- | --- |
| [Pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49570486412) and [merged app](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49577237522) | Both passed 110 core tests, 58 native tests and 67 packaging checks. |
| Local AppKit exercise | A read-only view stood in for a Rex pane. Five cases covered a wrapped line, stationary caret, processing notice, pane switch and exact advance. Each received one line in the original pane and restored the private clipboard. The test intercepted Command-V and used no microphone. A live retest of the fix in Rex remains open. |
| [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49583595962) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49583897850) | Both installed the app. The saved DMG and checksum matched the public assets byte for byte. |
| Public download | SHA-256 `1a028447c152358e98cf4f2880dacb21f73e7ad6e587872c9b05aaed3903d27e`. All 33 mounted files matched the signed app. Both Apple Development signatures passed verification. Gatekeeper rejected the unnotarized DMG and app on the test Mac. |

Repeat the [Rex and split-pane checks](#field-and-clipboard-checks) with a disposable local buffer. Review the line before pressing Return.

## Preview 6

[Preview 6](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.6) is version 0.1.0, build 6 for Apple silicon. The only app change is how the Settings sidebar handles focus. Preview 5 and Preview 6 use the same settings format.

1. Open Settings and click **Storage**. Storage should have a rounded highlight and Overview should have no outline.
2. With Keyboard Navigation on, press **Shift-Tab**. The focus ring should move to **AI Models** while Storage stays open. Press **Space** to open AI Models. The extra ring should disappear.
3. Return to Storage, move focus to another row and click Storage again. Check that only Storage is highlighted. Open a page from the waveform menu and the setup guide, too.

The new regression test failed six focus checks on the old code. It passed in six fresh runs after the fix. The Settings window also passed the checks above with isolated preferences. We checked both light and dark appearance and simulated Keyboard Navigation being off. This run did not include a full VoiceOver session.

| Check | Result |
| --- | --- |
| [Pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49550169980) and [merged app](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49556046000) | Both passed 108 core tests, 56 native tests and 67 packaging checks. |
| [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49562647544) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49562921604) | Both installed the app. The archived DMG and checksum matched the two public assets byte for byte. |
| Public download | SHA-256 `8f1e877cd581cd8f9bb0ef56e94152b7c571e1924baf0157bcb42c128a6252ee`. All 33 files in the mounted app matched the local build. The app and DMG passed Apple Development signature verification. Gatekeeper rejected both on macOS 27.0.1. This preview has no notarization ticket. |

## Preview 5

[Preview 5](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.5) is version 0.1.0, build 5 for Apple silicon. The Apple Development signatures on the app and disk image verified. The signing requirement matched the installed Preview 3 on the test Mac. **Gatekeeper rejected both the app and the disk image on macOS 27.0.1.** The preview has no notarization ticket. A successful install does not establish that the app will open.

| Check | Result |
| --- | --- |
| [Mac pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49494638024) and [merged build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49499380307) | The Git trees matched. Both hosted builds and local `make verify check-package check-release RELEASE_VERSION=0.1.0 RELEASE_BUILD=5` passed 107 core tests, 55 native tests and 67 release checks. The 150 inputs checked for signing matched the tested and merged versions. |
| Delivery and recovery | The original native tests found four failed assertions for pending text. The fixed version preserved it through blocked, cancelled and failed attempts. AppKit tests covered a nonactivating recording panel, isolated controls and a private pasteboard. A controlled clock tested the ten-minute expiry and delayed confirmations. |
| Profiles and preferences | Tests reproduced a race between overlapping model scans and verified that selection now waits for the newest result. With isolated defaults, the readers compiled from Previews 1–4 each exchanged Qwen and GigaAM settings with Preview 5. All eight round trips passed. Old builds refused revisions 5–7 without rewriting them and accepted the old format after the new entries were removed. |
| [Personal vocabulary](VOCABULARY.md) | Six speech settings, 720 synthetic clips per setting and three repeats produced 12,960 decodes with outbound IP blocked. Scores matched across repeats. With a separate 64-entry list, 64 test passages matched the expected spelling and 320 connected identifiers, flags, paths, email addresses and code samples stayed intact. |
| [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49504728177) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49504986951) | Both clean Mac installations passed. Homebrew marked Preview 3 upgradable. The [Actions artifact](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49504986951/artifacts/16862060882), public release and cask downloads matched the local disk image and checksum. The 33 files in the publicly downloaded app matched the signed bundle. |
| Download | The image SHA-256 was `37b34743394afc7b6eb06d3310779b6a9568af9988c84b37af30f8884dd75ea7`. Eight isolated Bash and zsh cases exercised the optional command on copies of the image and checked its failure paths. The installed app and its permissions were left alone. |

These runs did not use a live microphone, type into another app with Accessibility permission or exercise a complete VoiceOver session. Use the [manual checks](#manual-checks-that-require-a-consenting-user) for those paths. For a quick trial, [compare profiles and spellings](#try-the-bilingual-setup-profiles-and-spellings), then [test recovery](#verify-pending-text-and-copy-last).

## Preview 4

[Preview 4](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.4) is version 0.1.0, build 4, for Apple silicon. The Apple Development signatures verified. The preview has no notarization ticket. Gatekeeper rejected both the disk image and the app during a macOS 27.0.1 assessment.

| Check | Result |
| --- | --- |
| [Mac pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49470504454) and [merged build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49474120533) | The Git trees matched. Both runs and the local `make verify check-package check-release RELEASE_VERSION=0.1.0 RELEASE_BUILD=4` passed 90 core tests, 33 native tests and 67 release checks. |
| Focus in Rex | Four tests reproduced the Preview 3 failures. The fix passed those tests and three runs of seven focused tests. AppKit fixtures exercised read-only panes in the same window, changed focus, selected output and a separate search field. A private clipboard and intercepted Command-V events kept the test local. |
| Installed client | A process-only test using DictationKit recognized the running Rex 1.0.1-preview.2 client by its bundle ID and rejected a simulated background destination. Two disposable Rex panes received distinct bilingual samples through the CLI without an extra newline. The CLI test used no Accessibility events. |
| [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49477420954) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49477547588) | Homebrew recognized Preview 3 as upgradable. Both clean installations passed. The [Actions artifact](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49477547588/artifacts/16849288788) contained the same disk image and checksum as the [public release](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.4). All 33 files in the mounted app matched the local signed bundle. |
| Download | The disk image SHA-256 was `6dbc129c47ab6fad2be34df54e03b39094893ed11deba41b22bd977ad4f80ce1`. Eight isolated Bash and zsh cases checked the optional quarantine command and its failure paths. |

**Live Rex check.** The test process lacked cross-app Accessibility access. The complete microphone-to-pane path remains unverified. Use a local Rex session with **Privacy → Allow temporary paste** enabled. Avoid password prompts and remote sessions.

1. Run `rex window new "Dictation test" --shell=none -- /bin/cat` to open a tab that echoes text without executing commands.
2. Choose **Check Editor** from the waveform menu. Expect “Terminal pane found.”
3. Press **⌥ Space**, say “Проверь Swift” and press **⌥ Space** again. Look for one line with no automatic Return. If delivery is uncertain, check the pane before using **Copy**.
4. Close the test tab with **Control-C**. See the [split-pane test](#field-and-clipboard-checks) for focus changes.

## Preview 3

[Preview 3](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.3) is version 0.1.0, build 3, for Apple silicon. Gatekeeper rejected both the disk image and the app during a macOS 27.0.1 assessment. The Apple Development signatures passed validation. This preview has no notarization ticket.

| Check | Result |
| --- | --- |
| [Mac pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49372209161) and [merged build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49378428332) | The reviewed and merged Git trees matched. Both Mac runs and the local `make verify check-package check-release RELEASE_VERSION=0.1.0 RELEASE_BUILD=3` passed 88 core tests, 33 native tests and 67 release checks. |
| Spotlight | A real AppKit search field in a nonactivating panel accepted a bilingual query. The test kept a second editor unchanged. A separate fixture exercised conflicting app and system owners and rejected a mismatched window. |
| Terminal panes | A process-local, read-only text view and a private clipboard produced exactly one Command-V down and up for the original PID. Tests intercepted the key events before dispatch. A changed pane, disabled paste, selected output, denied access, lost clipboard ownership, a line break or a control character stopped the transfer. |
| Copy and recovery | The tests exercised an omitted range and a stationary zero range. The clipboard was restored before the recovery callback. The brief Copy panel remained nonactivating. A new request cleared the previous pending text. |
| [Homebrew installation](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49384695146) | Homebrew recognized Preview 2 as upgradable. The clean runner installed the cask. The [Actions artifact](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49384695146/artifacts/16806955054), public DMG and locally signed disk image were byte-identical. The mounted image matched all 33 files in the local signed bundle. The app’s designated requirement matched Preview 2. |
| Download instructions | Eight isolated Bash and zsh cases verified checksum and quarantine handling. A different download, missing file and absent quarantine attribute each failed safely. |

The test process had no cross-app Accessibility grant. Live checks in [Spotlight and the three terminal apps](#field-and-clipboard-checks) remain separate. In a terminal, an interactive program or a custom paste shortcut can interpret a single line. Avoid dictating passwords and check the pane before pressing Return.

## Preview 2

On 14 December 2026, [Preview 2](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.2) shipped as version 0.1.0, build 2, for Apple silicon. The app and disk image carry Apple Development signatures. They have no notarization ticket. A successful installation does not guarantee that macOS will allow launch.

| Check | Result |
| --- | --- |
| [Mac build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49354798019) | The pull request and main builds passed. Locally, `make verify check-package check-release RELEASE_VERSION=0.1.0 RELEASE_BUILD=2` passed both strict linters, 75 core tests, 32 native tests and 67 release checks. The signed development build retained its designated requirement across rebuilds. |
| [Homebrew install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49361153140) | A fresh Mac runner installed the preview cask and verified the app identity, Apple Development signature, arm64 binary and version. The local DMG, public download and downloaded Actions artifact contained the same 23,469,137-byte disk image. Its mounted app matched the signed local copy. |
| Editor detection | An isolated process replaced selections in a text view, text field, search field and combo box. Tests rejected a moved selection, different field, protected input and a read-only editor. A simulated unresponsive editor produced an uncertain result without a second write. A panel test used real controls with simulated permission changes and preserved **Copy**. |
| [Product page](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49366937075) | All six deployed files matched their source bytes. Eight Chrome tests passed against the live URL. The layout checks covered ten widths from 320 to 1920 pixels in Chrome and five widths from 320 to 1440 in WebKit. The public HTML and JPEG returned HTTP 200 to requests using the Slack, X and Facebook crawler user agents. |
| [Bilingual example](https://gamov.io/talk-dirty-to-me/#hex) | Three local runs on the same supplied transcript reproduced all three displayed styles. Local Qwen approved the Clean edit. The separate [recognition benchmark](BENCHMARKS.md#multilingual-recommendation) compares model settings on recorded audio. |
| [Local testing command](adr/0048-preview-quarantine.md) | The published checksum, README, release notes and site agreed. Under isolated home directories, Bash and zsh removed only the test copy’s quarantine flag after a checksum match. Mismatched bytes, a missing path or a missing flag returned a failure. A neighboring file and an unrelated attribute remained intact. |

**Earlier local permission check.** The running build on the reference Mac received a permission denial before it could inspect the editor, even with the switch enabled. A new signature can invalidate an earlier grant. The cause of this denial is unconfirmed. Follow the [field and clipboard checks](#field-and-clipboard-checks) with the running copy. No test changed the user’s privacy settings.

## Checks on 2026-12-14

The reference Mac ran macOS 27.0.1 on an Apple M5 Max with 64 GB. Version 0.1.0 (build 1) opened as a menu bar app. The packaged first launch showed the bilingual example on Welcome with Reduce Motion enabled. No microphone or Accessibility permission was granted by the checks.

| Command or check | Result |
| --- | --- |
| `make verify check-package` | Both strict linters passed. 61 Swift package tests and 27 native Release tests passed with zero skips. The app and benchmark built. The same checks passed in a second source copy under a path containing spaces using `/usr/bin/make`. |
| `codesign --verify --deep --strict "dist/Talk Dirty to Me.app"` | Passed for the extracted arm64 bundle. The hardened runtime is enabled. The only signed entitlement is audio input. |
| `unzip -tq "dist/Talk Dirty to Me.zip"` | No errors. This is a local ad hoc build. |
| `make run`, `make stop`, `make reset` | The original build ran from a fresh source copy with spaces in its path using system GNU Make. Stop succeeded and reset completed twice. |
| `.build/debug/model-tool verify gigaam qwen17 qwen06 parakeet whisper cleanup` | All six pinned revisions verified on the external drive. The app and command line have separate permissions. |
| `DictationBench status` | All five speech models and the Qwen text model installed. Apple Speech English ready and Russian unavailable. Apple Intelligence ready and able to handle English. Its Russian check returned false. |
| GigaAM setup and download | An isolated settings window selected GigaAM in an empty folder, cancelled a real transfer and verified that staging was empty. The retry showed progress and installed all 827,548,800 bytes. The file matched the verified external copy byte for byte. Checking the populated folder required no download. |
| GigaAM recognition | The offline [comparison](BENCHMARKS.md#multilingual-recommendation) covered all 477 public files. An isolated Release process switched through the five speech models and back, decoded a one-minute control, cancelled a running request, recovered, and tested Clean and Verbatim. |
| GigaAM launch and quit | The extracted bundle matched the packaged app. The signed app launched with temporary preferences and outbound IP blocked. It exited normally both during model loading and after warm-up. |
| Settings and panel | The five settings pages rendered in light and dark modes. The panel remained nonactivating during preparation, recording, processing and recovery tests. |
| Setup guide | All five steps rendered at 725 × 550 in light appearance and 790 × 610 in dark appearance. Local window key equivalents advanced and went back. The tests covered shortcut rehearsal, denied or restricted states, pending drives, stale requests, waiting copy text, reopening, skip, finish and failed saves. |
| Idle app window | After the packaged app launched, `top -l 31 -s 1 -pid "$pid" -stats pid,cpu,mem,threads,time` reported 0.0% CPU and 37M for all 30 intervals after the initial sample. This measures the app before loading a model. |
| [Optional comparison tools](LIVE-TRIAL.md) | The offline trial ran all seven samples in four comparison modes. The worksheet passed WebKit and isolated Chrome checks with simulated text insertion. Both browsers verified all 11 rankings in the results viewer. Chrome also exercised Return to expand a row, light and dark layouts from 320 to 1,160 pixels wide and no off-page requests or browser storage. |
| Editor fixture | A fresh Chrome profile loaded the four controls. An isolated WebKit view exercised selection replacement, focus, protected controls and reset on a second load. |

Live microphone recording, cross-application delivery, macOS 15 and 26 runtime behavior, changes to Apple Intelligence settings and login after a restart remain manual checks. The local browser probes exercised the test page only. Treat the [performance results](BENCHMARKS.md) and the live checklist below separately.

## What the automated checks cover

| Check | Evidence and limits |
| --- | --- |
| `make lint` | Swift formatting and strict SwiftLint on the package, app, tools and tests |
| `make core-test` | Audio conversion, noise checks, level buffer, denial and cancellation, shortcut state, manifests, checksums, record upgrades, bilingual styles, selection safety and isolated pasteboards |
| `make integration-test` | Release build with the real engine adapters, missing data, benchmark arguments, offline fallback, menu behavior, window layouts and panel focus |
| `make bench` | Builds the same speech and text implementations for measuring files without microphone access |
| `make package` | Checks the package lock, arm64 code, signature, Metal library, catalog and freshly extracted ZIP |
| `make check-package` | Checks the packaged signature, audio-only entitlement, statically linked decoder, licenses and catalog |
| `make run`, `make stop`, `make reset` | Launch and quit a local build and clean generated build products. Run reset twice to check repeatability. |

The Makefile rejects empty test runs and skipped cases. Native result bundles are under `.build/Checks/Native.*/tests.xcresult`. SwiftPM reports are in `.build/Checks/Core.*`. Cold builds on this Mac reported 117 C++17 extension warnings from MLX’s Metal headers and three unused declarations in transcribe.cpp. Beans `jbt0` and `p3hk` track them. The app’s Swift code compiles with warnings treated as errors. No warning suppression is configured.

The release signal check rejected seven non-speech inputs for each of seven engine choices. It ran before checking model availability, including for unavailable Apple Speech Russian. Qwen 1.7B and Whisper recognized both one-word controls. See [ADR 0029](adr/0029-signal-check.md).

The local checks include an offscreen `NSTextView` replacement, the secure subrole on an `NSSecureTextFieldCell` and a timed restoration on a private pasteboard. A process-local Carbon probe exercised the pressed and released event handlers, modified Escape, a registration conflict and teardown. It sent no input to another process.

## Manual checks that require a consenting user

Use an empty document and harmless sample words. Work with one copy of the app at its final path. Leave other people’s conversations and real password fields alone. Record the build, OS, language, destination, result and failure category in the live-validation bean. Do not include dictated text.

1. Open the app. Verify that the waveform appears and the guide opens on first use. Switch example languages. Close and reopen the app before finishing. The guide should appear again. Navigate with Return and ⌘←. Test the shortcut on Controls and verify that the keycaps react without recording.
2. Connect the chosen volume. If macOS asks for removable-volume access, allow it for this app or use **Storage → Allow Folder…** and select the model root. Verify that the speech status becomes Ready. The Mac controls each app’s access independently.
3. With Microphone off, try dictation. Denying access must leave the document unchanged and show a way to enable the microphone. Grant Microphone when ready. Select the system default and one available alternate input. Speak only the intended test sentence. The meter should respond. Verify start and finish sounds with the option on and off.
4. With Accessibility off, dictate into a new blank document. The app should offer **Copy** without inserting anything. Discard the pending text, then enable Accessibility for the packaged app. Reopen it if macOS asks.
5. Press **⌥ Space**, speak, press **⌥ Space** again. Repeat using **Hold to talk**. Test Escape during recording, with the shortcut modifiers held, after release while processing, and after switching apps. Cancellation before delivery must prevent insertion and clear pending text. The overlay must leave the original field focused.
6. Verify that very short taps leave no recording running. Let a recording reach one minute. Watch the final ten seconds count down and listen for the VoiceOver warning. It must finish without retaining the microphone. Disconnect a test input during capture and confirm a recoverable failure with no stale insertion.
7. Check light and dark appearances, reduced motion, reduced transparency and VoiceOver. Verify a static meter with reduced motion, readable status announcements, labels for icon buttons, keyboard access to settings and focus retention over a full-screen editor.
8. Enable launch at login only on a test account where that change is wanted. Confirm registration in Login Items and launch after login. Turn the option off and confirm removal. A consent or registration error must be visible.

### Rehearse without inserting

On **Practice**, first check the route back to **Speech** or **Access** when a requirement is missing. Once ready, record an innocuous phrase with the button and then with your shortcut. Only the guide should display the result. Switch away during recording and again during recognition. Neither run should place text in an editor, replace a pending manual result or alter the clipboard. Verify **Clear**, retry, Escape, and losing focus after a completed attempt. Click **Finish**, quit and relaunch. The guide should stay closed. Reopen **Setup Guide…** from the waveform and check that your choices survived. On a separate fresh profile, repeat with **Skip Setup** and postponed permissions.

### Try the bilingual setup, profiles and spellings

1. In a fresh test account, choose **Set up English + Russian with GigaAM** on Welcome. Verify that Speech shows GigaAM Multilingual v2 with the Multilingual hint. Choosing the preset alone should leave the model download up to you.
2. In **Settings → Profiles**, save your current setup as **Chat**. Change to the English hint and Verbatim and save **Code**. Alternate between them in the waveform menu. Verify that only model, language and style change. For a model that is no longer available, expect Storage to open with your previous setup intact.
3. Open **Settings → Vocabulary → Try an example**. Check “Проверь Kubernetes перед релизом.” Cancel and verify nothing was saved. Repeat and save it. In Natural, record a harmless phrase in **Practice**. Use **Teach a spelling** to preview a second correction using the words you actually see. Leave the step and confirm only explicitly saved entries remain.
4. Pause the list and verify it stops changing text. Turn it back on and compare Natural with Verbatim. Remove only the test entries. The spelling pass needs a matching phrase. A recognizer may already output the preferred spelling.

### Try both GigaAM-Dev downloads

1. From an empty test folder in **Setup Guide → Speech**, select **GigaAM-Dev**, then **GigaAM-Dev 10K (Experimental)**. Each should offer a 255 MB download. Selecting one should leave both files absent. Check that neither shows language hints or a pause toggle.
2. Download one in **Storage**. Verify that the other and Multilingual v2 are still absent. Download the other, save a profile for each in Verbatim, then switch between them from the menu. Relaunch and check the selected profile.
3. In **Practice**, compare “Проверь Claude Code и GitHub Actions” and “Мой сосед докер, работает на погрузке”. Watch for correct technical names and unwanted changes to ordinary words. Recognition depends on pronunciation.
4. Remove the inactive download from the test folder through **Storage**. Its profile should open Storage without changing the active model. Select Multilingual v2 from the recommendation and check that language hints return.

### Verify pending text and Copy Last

Use only test content on the clipboard. A manual copy replaces it.

1. With **Copy Last Dictation** off, create a pending phrase by speaking with the cursor outside an editor. Confirm the panel says **Copy only**. Run **Check Editor**, then start another recording and press Escape. **Copy Text** should still recover the first phrase. Enabling Copy Last afterward must leave the recent slot empty.
2. With Copy Last enabled, dictate into a blank TextEdit document. Check the app name and delivery method during capture. Look for the phrase exactly once. Use **Copy Last Dictation** and verify it changes only the clipboard. A Practice attempt must leave that phrase intact.
3. Create a different pending result. Check that the configured copy shortcut favors pending text. Repeat the test with **Discard Text**. **Clear Last Dictation** should clear the recent phrase and keep the pending slot and clipboard independent.
4. Leave a fresh confirmed phrase untouched for ten minutes. Copy Last should expire. Repeat with recovery disabled and after a restart. Neither path should recover an earlier phrase.

## Field and clipboard checks

Click in a scratch document, then choose **Check Editor** from the waveform menu. Check that the editor keeps focus, no recording starts and neither the text nor the clipboard changes. The message should identify direct insertion, temporary paste, secure input, missing permission or an unavailable field.

### Review an editor report

Use version 0.1.1 or later and a harmless clipboard item. The [report](adr/0065-editor-diagnostics.md) describes the last check. A later recording always checks the destination again.

1. Choose **Review Report**. Confirm that the display names a verified app locally, while the preview contains only version information and fixed categories. It must omit the app name, window title, URL, file path, cursor offsets, selected words, clipboard contents and dictated text. The clipboard should still hold the original item.
2. Click in a different scratch field, then choose **Check Again**. The old preview should close and the new result should describe that field. Reopen the preview. Choose **Copy Report** and paste into a scratch document. The text must match the preview exactly. Repeat using the waveform menu with the keyboard.
3. Repeat with a pending phrase. Copying the report and dismissing the panel should leave **Copy Text**, **Copy Last Dictation** and **History** unchanged. During a paste, the clipboard must finish restoring before another copy.
4. Check the empty password input in [Editor.html](../Tests/Manual/Editor.html). Expect a block with version information and no app or editor details. Confirm that **Check Again** recognizes an ordinary field after leaving the password input.

### Check the four reported apps

Use a consenting test account and synthetic text such as “Проверь Swift”. Record the app version, the predicted method and whether the phrase appeared exactly once. A simulated focus tree alone cannot establish live delivery.

| Target | Disposable destination | Expected result |
| --- | --- | --- |
| Rex | A local pane running `/bin/cat` | One line by temporary paste, with no Return. A pane switch before delivery prevents the paste. |
| Safari | The two text areas and the rich editor in [Editor.html](../Tests/Manual/Editor.html) | Temporary paste when enabled. Turning it off predicts Copy only. A read-only field receives no text. |
| Telegram | An empty Saved Messages draft | A verified composer receives the phrase once. Never send it. Remove the draft afterward. |
| Apple Notes | A blank local test note | The predicted method delivers to the original cursor. A selection change before delivery prevents the write. |

The local process check recognized Rex 1.0.1, Safari 27.0.1, Telegram 13.3.0 and Notes 4.13 and rejected conflicting foreground identities. For the separate WebKit exercise, wait for the test window and its first text area to appear in Accessibility before starting. In three consecutive runs, the sample appeared once in each editable control and the private clipboard returned to its original value. These checks used no microphone.

**Secure Input regression.** Use an empty note, an unsent Telegram draft, the local [Safari fixture](../Tests/Manual/Editor.html) and a disposable Rex pane running `/bin/cat`. Try **Check Editor** in each ordinary field. A verified text field in a window should report its delivery method even if a background application has Secure Input enabled. Use the fixture’s empty password field to check the explicit block. If the app cannot verify a destination under Secure Input, expect a separate explanation and no recording. Never type a password for this test. See [ADR 0062](adr/0062-secure-input-and-focused-controls.md).

An isolated WebKit window loaded the fixture on macOS. With both values of the system signal supplied to the production resolver, the two text areas and the rich editor were ready. The read-only input offered manual delivery with the signal off and refused recording with it on. The empty password field reported a secure subrole in both cases. Returning to the second text area restored readiness. This check used a private pasteboard and did not touch Safari’s tabs.

**Safari page insertion.** In [Editor.html](../Tests/Manual/Editor.html), select the bracketed phrase. With **Privacy → Allow temporary paste** on, expect Check Editor to report temporary paste. Dictate a sample once. Verify the surrounding words, the caret and restoration of a harmless prior clipboard item. Repeat in the empty text area and inside the bold text. The page controls pasted styling. With temporary paste off, expect Copy and no automatic write. The address bar keeps its normal detection. See [ADR 0063](adr/0063-safari-page-insertion.md).

In the isolated view, a separate process attempted a direct write in each editable control. All three remained unchanged. With the Safari policy, the test routed a single paste to WebKit using a private pasteboard and the macOS Services interface. All three edits moved the caret by the expected amount and restored the previous item. The rich editor kept the surrounding bold brackets and rendered the new phrase as plain text. This checks the WebKit control and the delivery decision. A keyboard shortcut in the real browser still needs a live trial.

### Check Claude Desktop and Google Chrome

Use a separate, empty **New Chat** in Claude Desktop and open [Editor.html](../Tests/Manual/Editor.html) in a fresh Chrome profile. Use only disposable text. Leave the chat unsent.

1. Turn on **Privacy → Allow temporary paste**. Focus the Claude message box and choose **Check Editor → Review Report**. Expect **Temporary paste**, **Web editor** and **Single range**. The app name should appear only in the local summary.
2. Dictate a short phrase. Check that it appears once, the caret follows it and the clipboard returns to its previous contents. Clear just the sample without pressing Return.
3. In Chrome and Brave, repeat in the empty text area and over the bracketed text in the other two editors. Check the surrounding words and confirm that the read-only and password fields stay unchanged.
4. Turn temporary paste off. Expect **Copy only** in these web fields and no automatic edit. Turn it back on, then change the destination during a recording. Neither field should receive the text. A browser address bar should keep its usual behavior.

**Observed on macOS 27.0.1.** A local probe used the insertion service from 0.1.2 and the [updated service](adr/0066-web-editor-paste.md) in the same blank Claude Desktop 19.39161.1 chat. The direct write produced the unconfirmed warning and left the field empty. Temporary paste inserted a bilingual sample exactly once. The first cleanup check was inconclusive. A second check confirmed the composer was empty. No message was sent.

In an offline Chrome 159.0.8154.113 profile, direct writes returned success but produced zero input events in the three editable controls and a blank rich message box. Temporary paste produced one input event and the expected caret in each. The rich editor changed spacing around the bold boundary while preserving the phrase and surrounding words. The read-only and password fields stayed untouched. Both probes used synthetic text without recording audio.

### Check Grok Bot and Visual Studio Code

Use a blank, unsent Grok Bot message and a disposable text file in the stable VS Code app. Copy a harmless word to the clipboard first. See [ADR 0068](adr/0068-grok-vscode-insertion.md).

1. Enable **Privacy → Allow temporary paste**. In each editor, choose **Check Editor → Review Report**. Expect **Planned delivery · Temporary paste**, **Web editor** and **Single range**. This check should leave both the field and the clipboard untouched.
2. Dictate “Проверка Swift 42” in each editor. Expect the phrase once, the caret after it and no warning. Verify the previous clipboard item in a scratch document. Clear the Grok sample without sending it.
3. In VS Code, select one word between two others and dictate a replacement. Save the file and check the surrounding words. Switch files during a second recording. Neither file should receive that phrase.
4. Check the integrated terminal in a disposable VS Code profile. It must not receive a code editor paste. A protected or ambiguous field must not receive any keystrokes.
5. Disable temporary paste. Expect **Copy only** in both editors. Dictation should leave the field and clipboard untouched until you choose **Copy**.

**Observed on macOS 27.0.1.** A separate process ran the 0.2.0 insertion service in an empty Grok Bot 1.13.1 composer and a blank file in an isolated VS Code 1.150.0 profile. Both reported a single selection and writable selected text. Direct insertion produced the unconfirmed warning in each field. Both fields stayed empty.

In Grok Bot, the updated service refused a protected clipboard without changing it. With an ordinary clipboard, one paste inserted the bilingual sample once and the caret advanced by the expected amount. No warning followed. The probe removed just the sample and confirmed that the draft was empty. No message was sent. These checks used synthetic text without microphone input.

In VS Code, a paste trial in a blank file inserted the sample once. The updated service also replaced the selected word in `prefix sample suffix` in a fresh profile. The saved bytes matched the expected text in both trials. Undo restored the selection fixture. With temporary paste disabled, both apps offered Copy and left the clipboard and fields unchanged.

### Check typing access and clipboard recovery

1. With typing access off and Secure Input inactive, use **Check Editor**. Expect **Access…** and a dismiss button. Repeat with a short dictation. Expect **Copy** as well. Opening Privacy must require a click.
2. Click **Access… → Show App in Finder**. Check that Finder selects the running copy. **Check Again** should explain a continued denial. No transcript should be pasted into Finder or System Settings.
3. Choose **Open Settings…** and allow the running app. On macOS 27.0 through 27.2 the pane is **Device Control and Data Access**. Earlier versions call it **Accessibility**. On macOS 27.3, use **System & App Protection Override** for the intended editor. Within two minutes the warning should update automatically. For a later change, use **Check Again**. A pending result must remain available through **Copy**.
4. If the switch was already on and the fresh check still fails, save any pending text with **Copy** before quitting the app. In the pane, remove only the old Talk Dirty to Me entry with **−**. Use **+** to select the copy shown in Finder, enable it, and reopen that same app. Never reset unrelated permissions.
5. Return to the test field and choose **Check Editor** again. A new dictation should target that field. A consent change must never replay a previous request.

Start with an empty scratch document. Insert `Before [replace me] after`. Select the bracketed portion. Dictate a short English phrase, then a Russian phrase and then a mixture. Only the selection should change, once. Move the caret or click a different field while processing. The app should offer manual recovery instead of inserting at the changed location.

Copy harmless formatted text before testing a destination that needs paste. Paste the original clipboard in a second blank document after the app finishes. The text and formatting should match. During another transfer, copy a different test value. The newer value should win. An ordinary editor that hides the caret should offer manual copy. Only the verified terminal and Spotlight paths allow an explicitly absent range. A copy before the final check should prevent the simulated paste. Turn **Allow temporary paste** off and confirm that a destination requiring paste now offers manual copy. If the app cannot verify the post-paste caret, check the document before using **Copy**. A manual recovery prompt alone does not establish successful insertion.

| Destination | Safe fixture | Pass condition |
| --- | --- | --- |
| TextEdit | New unsaved plain text and rich text documents | Selection replaced once. Undo works in the editor. |
| Safari and Chrome | Open [Editor.html](../Tests/Manual/Editor.html) locally in each browser | Check both text areas and the bold text in the rich editor. A changed destination, read-only input and empty password input stay unchanged. The secure input blocks dictation. |
| Claude Desktop | A new, empty, unsent chat | One phrase appears once. The app never sends it. With temporary paste off, the message box stays empty. |
| Grok Bot | An empty, unsent message | One temporary paste. Leave the draft empty after testing. |
| VS Code | New untitled file | A verified editor uses temporary paste. With the option off or multiple reported selections, expect Copy only. |
| Cursor | New untitled file | Check Editor should find a single cursor after the renderer exposes its controls. A selected range changes without moving to another editor. If the app reports multiple selection ranges, only Copy should be offered. |
| JetBrains IDE | New scratch file | Repeat with an active completion popup and with it closed. Record any manual-only case. |
| Spotlight | Open a blank scratch document first. Then open Spotlight with Command-Space. Use the dictation shortcut while the search box is active. | Only the query changes. No result opens. Repeat and dismiss Spotlight during processing. The document must remain blank and Copy must be available. |
| Terminal, iTerm2, Ghostty and Rex | Use an empty disposable editor buffer in insert mode inside each new terminal pane. Enable **Privacy → Allow temporary paste**. Dictate a line long enough to wrap. | **Check Editor** identifies a terminal pane. The line appears once without Return. If the same pane reports a different cursor position than expected, the panel stays closed and **Copy Text** remains in the waveform menu. Inspect the line before copying. |
| After a terminal paste | Once the line appears, switch to another pane before clipboard restoration finishes. | If the app detects lost focus after sending the paste, a brief prompt asks you to check the original pane. The app sends no second paste. The phrase stays available for Copy. |
| Terminal focus changes | Use two empty buffers in separate panes. Repeat with output selected, with temporary paste disabled and with a multiline result. | Switching panes during processing, selecting text, blocking paste or providing a multiline result must leave both buffers alone. Check **Copy**. Use **Discard Text** when finished. |
| Rex split panes | Open two empty scratch buffers in a new local split. Start dictating in the left buffer, then click the right buffer before stopping. Repeat while staying in the right buffer. | The first result stays available for Copy and both panes remain empty. The second appears only on the right. A search field should report an ordinary editor. Rex Remote Control is unnecessary. |
| Slack and Messages | Only with permission, use an unsent self-draft in a test account | One replacement and no send. Delete the draft before leaving. |

Each application needs a live result. Direct AX and verified paste both count as insertion. Record manual-only outcomes separately, including the displayed reason. Do not log a transcript or document content. The local browser fixture has no scripts, submit action or external resources. Reload the page to reset all fields.

## Models, fallback and privacy

1. Select an empty test folder. Open **Setup Guide → Speech → Select GigaAM**. Choose **Download 827.5 MB** and wait for the percentage to advance. Choose **Pause**. Quit, relaunch and confirm that the unfinished revision is unavailable. Choose **Resume**, wait for completion, verify with `swift run model-tool verify gigaam`, then confirm the installed row appears first in **Storage**. Check **AI Models** and try both Multilingual and English in **Practice**. Verify the prompt and progress behavior described in [ADR 0072](adr/0072-resumable-model-downloads.md).
2. Quit before disconnecting the test volume. Reopen the app. It should report the missing drive and avoid downloading to another path. Reconnect, return to Settings and verify readiness. Test removal only on a disposable installed revision. Confirm it appears in Trash. Restore the original model folder.
3. In **Verbatim**, compare the words with raw recognition. In **Natural**, check punctuation, spacing and technical names. In **Clean**, test fillers, repeats, restart fragments, measurements and bilingual technical terms. A rejection should keep the words. An unavailable editor with no fallback should keep the original transcript and explain why.
4. On a test Mac with Apple Intelligence enabled, confirm that a supported English edit can use Apple. Repeat with unsupported Russian or mixed input. With Qwen enabled and installed it can handle unsupported text. With fallback disabled the original text should survive. On a separate disabled, preparing or unsupported system, repeat the supported-language test. Use the automated policy tests when a system state cannot be changed safely. Mark the live state unverified.
5. Repeat with previously installed models while offline. Check microphone indicators, process traffic, model state and files written in Application Support. No dictation session should fetch weights, contact a transcription service or leave an audio or transcript log. Repeat after a failed decode and after Escape.
6. Verify **Settings → Privacy** still reports the actual permissions. Quit after a paste test and check that the previous clipboard was restored when still owned. Revoke any consent granted solely for testing through System Settings.
