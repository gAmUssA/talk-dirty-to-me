---
# talk-dirty-to-me-xcvq
title: Evaluate Telegram TinyASR for Russian, English and Ukrainian
status: completed
type: task
priority: normal
created_at: 2026-12-29T23:54:42Z
updated_at: 2026-12-30T00:55:06Z
---

Research only. No product change, submission or public release.

- [x] Pin model and implementation sources. Verify available languages, formats, licensing, keyboard behavior and runtime constraints.
- [x] Compare the supported model variants on prerecorded audio with exact references and the app’s current options. Keep the microphone, clipboard and user conversations untouched.
- [x] Record reproducible counts, tradeoffs, blockers and feasible next steps for the Mac app and keyboard use.

Pinned TelegramMessenger/TinyASR 0b8ad96c and dkaraush/tinyasr c2e03f26. The v10 C API successfully decoded en, ru and uk from a single multilingual file in a Swift 6 test under network and microphone denial. All 34 Rust tests passed with TinyLID. No app dependency changes.

## Comparison on recorded speech

We evaluated the pinned 31.85 MiB en-ru-uk pack plus the Silero VAD (33.70 MiB compressed together), with optional TinyLID (37.40 MiB total). A Swift 6 test linked tinyasr's c-api Rust static library targeting arm64 macOS 15. It used 16 kHz mono PCM, four threads and beam width four. The file and session APIs accepted en, ru and uk. Both rejected ua, auto, lists and empty codes. A silence check produced no words. Neither runtime nor models were added to the app.

On all 2,172 Google FLEURS test readings, the app's word edit scorer measured 1,200 / 14,573 English, 1,019 / 15,098 Russian and 948 / 14,371 Ukrainian with the language supplied. Whisper with the same hint scored 719, 810 and 1,035 edits. GigaAM Multilingual v2 with no hint scored 761 and 586 on English and Russian. TinyASR merits a small optional Ukrainian engine trial. It is weaker on English, Russian and mixed technical dictation.

TinyLID chose correctly for 2,153 full clips. It routed 18 Russian clips to Ukrainian and one Ukrainian clip to Russian. That increased the word edits to 1,243 in Russian and 954 in Ukrainian. On the first second of 210 clips, 84 were correct, 19 wrong and 107 had no answer. The first three seconds scored 198 correct, 11 wrong and one with no answer. A selected language should take precedence.

## Reproduction and limits

- [TelegramMessenger/TinyASR](https://huggingface.co/TelegramMessenger/TinyASR/tree/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models) and [dkaraush/tinyasr](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) are Apache-2.0. Retain the [Silero notice](https://github.com/snakers4/silero-vad/blob/master/LICENSE) in any future integration. Build the runtime with `cargo build --offline --locked --release --features c-api`. Test with the decompressed TinyLID model and the same flags.
- Use [Google FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) (CC BY 4.0), en_us, ru_ru and uk_ua, test splits, reference column three, sorted by SHA-256 of the WAV filename. Use the first 70 clips under 30 seconds per language for the short test. Supply PCM in one-second chunks, drain at each step and at finish, respect word joins, use Natural then DictationKit.Score, including empty results. Rechecked all 2,172 files for duplicate audio hashes and rescored the predictions. Model and test material remain on StudioStack.
- On the [prior bilingual readings](../docs/PROFILE-ACCURACY.md), TinyASR with Russian selected kept 1,117 of 2,093 English words across 337 recordings from one reader. GigaAM with the English hint kept 1,883. For 384 synthetic technical prompts, a 32-name glossary in the file decoder title field at 1.5 improved case-sensitive token matches from 54 to 113. It introduced no names in 24 controls and cost five more ordinary Russian edits. These tests cannot predict a particular speaker's results.
- On 210 clips the file decoder took a median 58 ms, p95 126 ms warm on the M5 Max. Three runs agreed on all 284 word edits out of 4,206. With 20 ms input chunks every standard session produced provisional text. The median first update followed 1.28 s of input. The first normalized word agreed with the final word in 118 of 210. The standard stream made 296 edits on both runs. Low CPU mode made 313 and 308, with five final outputs changing. The native session adapts its timing to load. Preview hypotheses only in the panel and wait for final text before inserting.
- [Telegram Android](https://github.com/TelegramMessenger/Telegram-Android/blob/4a0740dc2a41e53bbb563eee9dafdcf3999bb8d7/TMessagesProj/src/main/java/org/telegram/ui/Dictation/DictationRecognizer.java) prioritizes keyboard information and can replay audio. With the pinned v10 API each decoder takes one language. A new selection needs a fresh decode. [Apple’s iOS extension guidance](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html) rules out direct microphone use inside a third-party keyboard. That limitation is separate from the Mac app.

## Summary of Changes

Confirmed English, Russian and Ukrainian in the same small pack. Recommend an optional Ukrainian-focused trial after planning a pinned static library build, verified two-file downloads, storage checks and release tests. Keep GigaAM for mixed speech. The Mac keyboard control is tracked separately in talk-dirty-to-me-urp2.
