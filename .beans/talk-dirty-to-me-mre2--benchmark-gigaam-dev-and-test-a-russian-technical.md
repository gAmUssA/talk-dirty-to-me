---
# talk-dirty-to-me-mre2
title: Benchmark GigaAM-Dev and test a Russian technical dictation option
status: completed
type: task
priority: normal
created_at: 2026-12-18T16:09:35Z
updated_at: 2026-12-18T18:34:31Z
---

Check the posted GigaAM-Dev and 10K results against stock v3, the v4 parent and the current Mac app. Keep personal audio and the installed app untouched. Use [the existing language study](../docs/BENCHMARKS.md) as a baseline.

- [x] Pin the models, provenance and licenses and check the claimed changes.
- [x] Confirm the app decoder and language behavior on real GGUF files.
- [x] Compare raw technical terms, mixed speech, everyday Russian and timing on matching audio.
- [x] Decide how the app could use the models, document the evidence and preserve the existing default.
- [x] Verify the chosen path and record the limitations and reproduction steps.

Verified the [two community Q8_0 files](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/tree/102584fc3d286fb9bbfdffdec223141fe8000a2f) against the published checksums and Hugging Face LFS metadata. Both are 255,076,352 bytes with MIT attribution files. Against the [v4 parent](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/tree/442d9ac7b0e71f6db48ad8021600a51bf48509c8), the GGUF header including tokenizer and 340 of 348 tensor payloads were identical. The eight different prediction and joint tensors store 1,580,225 values. [The converter](https://github.com/handy-computer/transcribe.cpp/blob/fcdf11ce393741db1bf7a84c9d3b6d74c6684866/scripts/convert-gigaam.py#L85-L88) adds two 1,280-element LSTM biases into one. Counting both in training would give 1,581,505. This cannot verify the training data, process or time.

The current native recognizer loads only the Multilingual v2 variant. An isolated Swift probe against the same transcribe.cpp 0.6.0 archives loaded both community files on Metal under a denied outbound network policy. It pinned each file and checked the v4 variant. All six initial clips agreed under automatic, English and Russian settings. Only Multilingual v2 has a language conditioning table. The general mixed corpus reproduced the original v3, v4 and Multilingual v2 scores. The signed Hex 3.8.1 CLI accepted both custom imports in temporary storage and transcribed a synthetic example locally.

The requested integration includes both optional downloads. Label 10K experimental. The existing model, default and bilingual recommendation stay available.

- [x] Give each download a pinned catalog entry, verified folder and compatible preference and profile record.
- [x] Wire each selection through the native decoder, benchmark, onboarding, AI Models and Storage.
- [x] Exercise real downloads, offline decoding and model switching in a separate test environment.

The new IDs failed lookup in the initial red test. All 31 focused model, preference, profile and phrase tests now pass, including revision 8 only for a current or saved Dev model. Fixed the eight-profile limit test to exercise overlapping groups of eight as the number of speech engines grows. The production model tool installed both pinned files through HTTPS under an isolated home, verified them offline and reused them in reverse order. Both copies matched the independent research downloads byte for byte.

Added the two optional selections and the [model and preference contract](../docs/adr/0067-gigaam-dev-models.md). The 10K label includes Experimental. The onboarding and AI Models screens explain the difference and offer Use Multilingual v2. Both use the static Metal decoder, a separate verified file, no language hint and the existing 25-second window policy. `make lint` and all 83 native integration tests passed. Checked the real window captures and switched from Dev back to Multilingual v2 via its button.

Swapped the two equal-size files under the isolated model-tool home, checked that SHA-256 rejects each swap, restored both, verified the Multilingual v2 control and denied outbound IP for all native decoding. A separate instrument linked the production LocalEngines source, switched five choices in the same process and recovered identical Dev results after returning. On eight long public files it split seven at pauses, retained every sample and ran one through unchanged. Stock main and the feature worktree both failed the same eight AppKit NativeEditorTests while macOS reported a locked desktop, as in the earlier [editor diagnostic](talk-dirty-to-me-leg6--explain-check-editor-failures-and-let-users-copy-a.md). The suite needs an unlocked desktop for full verification.

The native decoder produced identical output on all three passes of each primary set. The production app separately covered 2,497 clips per setting, including 370 podcast clips. The two community downloads stay optional. The decision and rollback behavior are in ADR 0067. Short prompts favor 10K on the Russian-voice subset. The English hint on Multilingual v2 kept 1,883/2,093 marked terms in mixed speech, ahead of Dev (1,740) and 10K (1,674). Neither the new default nor an automatic replacement list is justified. No change to existing installs.

The preview DMG passed verification and 83 preview integration tests. Stable passed all 85 native integration tests, package verification, 187 release checks, both lint targets and the 13 site tests. A complete core rerun had 148 assertions across the same eight locked-desktop tests as the unmodified base. The release verification remains open until they can run with a key window. The research archive includes checks for the new model IDs and simulated downloads under an isolated home.

After the desktop unlocked, all 152 core tests passed twice, including all eight native-editor cases. The complete stable build passed 86 integration tests and all 187 packaging and release checks. Preview passed 84 integration tests and made a verified DMG. Coverage now includes selecting a saved profile when only one of the two equally sized downloads is present. The missing model keeps the current profile intact.

The original prompt set covered only 16 packages and tools. A follow-up will test 100 different development names across JVM, data systems, Apple development, Python and web tools. Freeze the spellings and phonetics before testing. Report the separate results for one Mac voice and all 18 Silero voices. Keep them out of the original 320 counts.

- [x] Test 100 additional developer names and check whether the 10K advantage holds across voices and categories.

The first comparison did not cover the initial app selection on the same two ordinary speech sets. Extend the control to check whether the developer models improve ordinary Russian or lose English accuracy relative to that baseline.

- [x] Check Qwen3-ASR 1.7B on the identical 775 Russian and 647 US English files with the app's default language and pause handling.

Manual swaps caught equal-size corruption on this Mac. A small fixture can exercise both catalogs in CI without fetching model files.

- [x] Test independent catalog validation and same-size model swaps with both downloads present.

The new three-byte fixture mirrors two same-size downloads at one revision and distinguishes their expected digests. On a temporary copy with file verification removed, the new test failed on both swaps. In the real worktree Swift Testing passed all four focused checks, including rejecting the wrong data, verifying the intact sibling, restoring each file and rejecting invalid definitions independently for all three GigaAM entries.

The 100 additional names each had 19 readings. All 21 decoder batches were repeatable. The five supported model and hint combinations matched both LocalEngines and DictationBench. On 1,800 Silero clips 10K scored 925 exact hits, Dev 814 and v2 with the English hint 807. On 100 Milena clips those scores were 23, 19 and 42. The 10K lead over Dev had a paired 95% interval of −0.3 to +12.7 points across Silero names. It led in four groups, lost in web tools and missed every SwiftLint spelling. The new [comparison and vocabulary examples](../docs/GIGAAM-DEV.md) report both strengths and losses. No spellings ship enabled.

During the offline report stress test Chrome reported “too many WebMediaPlayers” after hundreds of quick recording changes. The native dictation app does not use this player.

- [x] Reuse one player in the local report and verify playback after all 736 listening views and filter changes.

Chrome passed 1,632 layout, audio and interaction checks on the draft. Every displayed transcript matched its source, including all 4,416 model and recording pairs. A deliberate audio swap and a mislabelled transcript each failed the check. The instrument now reuses a single player and still plays after rapid changes. A native WebKit view verified six sections, 2.374 seconds on the initial sample and muted playback followed by a stop on navigation.

The model card also quotes 10.66% and 12.20% word error on mixed speech. Our scorer already measures both ё policies. Show how these affect the comparison with the exact same CLI and recordings.

- [x] Check and expose the effect of scoring ё as е on mixed speech in the comparison and offline report.

On 6,726 words, folding ё into е removed 38 of 753 edits from Hex Dev and 37 of 856 from 10K. The resulting 10.63% and 12.18% are close to the published 10.66% and 12.20%. This is a sensitivity check. The original scorer is unavailable. The new switch failed the initial browser test and passed the repeat with both run modes. Switching engines preserves the selected scoring rule. The table and bars agree on both measures.

The Qwen control kept automatic language selection and pause handling, and used Verbatim for comparison. All 24 batches produced the same transcripts as their respective repeats. Qwen made 1,187 errors on 15,098 Russian words (7.86%) and 641 on 14,573 English words (4.40%). The pause detector split 212 Russian recordings and 72 English. A separate replay from nine pinned model inputs reproduced the initial 18 batches and their scores. The original default is unchanged.

Completed three passes of the same 40 short clips for seven decoder, six app and four Hex configurations. All timing predictions or app scores matched the larger short-prompt set. Dev and 10K measured 15.1 and 15.5 ms in the warm app with Natural formatting. New Hex processes took 211.0 and 215.2 ms. We found 172 exact Dev hits against 29 v3 and 66 v4 hits in the independent 313-mention podcast test. Removing 102 LLM mentions left 111 Dev and 27 v3 hits. The claim about short prompts did not transfer to the Mac or balanced Silero tests.

A separate input build reproduced the FLAC and PCM sets, podcast alignment and clips. Replaying the scoring against these inputs reproduced the saved results and final offline report byte for byte. Eight tables with 264 values and 180 target spellings matched the evidence. All 112 local documentation targets and 14 public study sources passed. The final comparison passed 2,205 Chrome checks plus WebKit playback, six views and section changes. The [study](../docs/GIGAAM-DEV.md) describes the score rules, author claims, controls and one-clip check. The external study archive includes the isolated replay instructions, without check-in of recordings or model data.

## Summary of Changes

Added optional GigaAM-Dev and GigaAM-Dev 10K (Experimental) downloads to setup, settings, saved profiles and the benchmark. Each model has its own verified storage, ID and warm decoder selection. Qwen3-ASR 1.7B stays the initial choice and Multilingual v2 stays the bilingual recommendation. Use Dev for Russian tool names and try 10K for packages. [ADR 0067](../docs/adr/0067-gigaam-dev-models.md) covers decoder reuse, preference versioning and rollback. The study and tests above document accuracy, speed and limitations. Fresh Qwen diagnostic output and the reported Grok insertion problem have independent follow-up beans.
