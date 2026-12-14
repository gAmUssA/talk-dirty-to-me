# Local measurements for the Hex comparison

14 December 2026 · [Recommendations and model capabilities](HEX-REVIEW.md) · [Live test](LIVE-TRIAL.md) · [App benchmarks](BENCHMARKS.md)

**The strongest Q8_0 configuration retained 1,883 of 2,093 marked terms (90.0%).** GigaAM Multilingual v2 with English conditioning made 605 word edits in 6,726 mixed words. Using F16 instead added just one term. The same Q8_0 weights on Auto lost 89 more terms but made 13 fewer Russian-only edits. The 95% exact-term target remains open.

The main app now offers **GigaAM Multilingual v2**. See the [in-app comparison](BENCHMARKS.md#multilingual-recommendation) for the linked decoder and available hints. The tables here preserve the original research conditions.

## Reading the results

On the evaluation Mac, open `dist/Model Results.html` for [interactive rankings](LIVE-TRIAL.md#4-explore-the-recorded-benchmarks). The app filter shows the standard MLX paths measured here. It excludes language-specific Apple Speech and research-only variants. This document includes the additional tests and the source revisions.

- **Material.** The [published selection procedure and attribution](BENCHMARKS.md#public-recordings-and-attribution) produced 477 distinct files. There are 70 English and 70 Russian recordings from Google FLEURS and 337 Russian sentences with embedded English terms from CS-FLEURS and its tagged annotations. The latter are constructed prompts read by **one speaker**. The last 177 clips were held out during the original app work. They have now been used in repeated experiments. Treat these figures as exploratory.
- **Scoring.** The [app scorer](../Sources/DictationKit/Evaluation.swift) counts whole-word insertions, deletions and substitutions. WER divides their sum by all reference words. An exact term needs all its normalized words consecutively, anywhere in the output. Each distinct marked term counts once per clip. Case and punctuation do not affect either score. A model can get a word in the right alphabet while spelling it wrong.
- **Hardware.** Apple M5 Max, 64 GB, macOS 27.0.1. The native MLX probes used the Release app’s model revisions, signal check, phrase settings and Natural formatting. The other rows used [Hex’s pinned transcribe.cpp revision](https://github.com/anomalyco/transcribe.cpp/tree/e5570b1e4584eacfb075d245366dc22a940e0f6e) on Metal with one decoder CPU thread. The latter outputs were scored directly. We did not run the full Hex application.
- **Inputs.** Mono 16 kHz, one clip at a time. The default was automatic whole-file recognition for transcribe.cpp. Requested segment timestamps where supported. “App” identifies the MLX path. Rows marked “32 hints” are experimental for both runtimes. GigaAM v3 only received Russian and mixed files. The two additional GigaAM models are outside Hex’s catalog.
- **Timing.** Mixed recordings last a median 9.30 seconds. Each fresh process decoded a duplicate first clip for warm-up, excluded from results. The last column shows the median and 95th percentile for the subsequent 337 mixed clips. It excludes model load, device input, WAV reading, editor delivery and cold startup. The MLX measurement includes signal checks, segmentation and formatting. Streaming feeds the audio as quickly as possible. Compare these as observed configurations on this machine.
- **Integrity.** All 21 pinned files and two extra variants passed byte count and SHA-256 checks twice. The primary research folder holds 21 Q8_0 GGUF weights and two Q5_0 GGML weights, 21,876,744,296 bytes total. The Norwegian and Swedish downloads share a filename. Their local names and hashes differ. The timed processes ran with outbound IP connections denied.

## Main comparison

Rows are sorted by exact terms. For Multilingual v2, [Auto means the default embedding without a language hint](https://github.com/anomalyco/transcribe.cpp/blob/e5570b1e4584eacfb075d245366dc22a940e0f6e/src/arch/gigaam/model.cpp#L123-L129). The decoder does not identify a language. The first two count columns include the corresponding percentage. English and Russian columns give edit counts. The links identify exact model revisions. App rows with hints are benchmark experiments only.

| Configuration | Exact terms / 2,093 | Mixed edits / 6,726 | EN edits / 1,445 | RU edits / 1,092 | Warm ms p50 / p95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| [GigaAM Multilingual v2](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01), English hint | 1,883 (90.0%) | 605 (9.0%) | 59 | 49 | 53 / 78 |
| [GigaAM Multilingual v2](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01) | 1,794 (85.7%) | 662 (9.8%) | 60 | 36 | 53 / 79 |
| [GigaAM v4](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/tree/442d9ac7b0e71f6db48ad8021600a51bf48509c8) | 1,787 (85.4%) | 708 (10.5%) | 78 | 39 | 24 / 81 |
| [Whisper Turbo](https://huggingface.co/handy-computer/whisper-large-v3-turbo-gguf/tree/d222c9f621c1128299248f2ded4d8a1820519780), 32 hints | 1,589 (75.9%) | 1,135 (16.9%) | 73 | 39 | 191 / 221 |
| [App Whisper Turbo](../Sources/DictationKit/Models.json) | 1,492 (71.3%) | 1,353 (20.1%) | 69 | 61 | 142 / 281 |
| [Fluid Speech Pro](https://huggingface.co/TalkMate/fluid-speech-pro-gguf/tree/d59dc79f7e04715c5b0ba07f01106f71ebea97dc) | 1,431 (68.4%) | 1,261 (18.7%) | 62 | 48 | 81 / 125 |
| [Whisper Turbo](https://huggingface.co/handy-computer/whisper-large-v3-turbo-gguf/tree/d222c9f621c1128299248f2ded4d8a1820519780) | 1,359 (64.9%) | 1,265 (18.8%) | 72 | 39 | 192 / 225 |
| [App Qwen 1.7B](../Sources/DictationKit/Models.json), 32 hints | 1,337 (63.9%) | 2,111 (31.4%) | 66 | 61 | 250 / 432 |
| [Orukeet](https://huggingface.co/handy-computer/orukeet-gguf/tree/c5511a3850fce1cbbfa5d94ef815966e1d99275f) | 1,332 (63.6%) | 1,627 (24.2%) | 73 | 48 | 77 / 116 |
| [App Qwen 1.7B](../Sources/DictationKit/Models.json) | 1,323 (63.2%) | 2,076 (30.9%) | 56 | 62 | 243 / 431 |
| [Parakeet Ultra](https://huggingface.co/handy-computer/parakeet-ultra-gguf/tree/a1539be1b849ea7463b88343e5277b373d0c4ea9) | 1,235 (59.0%) | 1,385 (20.6%) | 66 | 48 | 74 / 111 |
| [Qwen3-ASR 1.7B](https://huggingface.co/handy-computer/Qwen3-ASR-1.7B-gguf/tree/0e0a596e3959c3f3f2ab7d443a5b6f0f4a4bba6f) | 1,172 (56.0%) | 2,273 (33.8%) | 51 | 47 | 254 / 432 |
| [Parakeet TDT v3](https://huggingface.co/handy-computer/parakeet-tdt-0.6b-v3-gguf/tree/85ac09ea12fc4b1112fa76810059364bc6adc9de) | 1,106 (52.8%) | 1,644 (24.4%) | 71 | 49 | 80 / 124 |
| [App Qwen 0.6B](../Sources/DictationKit/Models.json) | 1,082 (51.7%) | 2,722 (40.5%) | 105 | 156 | 275 / 503 |
| [Qwen3-ASR 0.6B](https://huggingface.co/handy-computer/Qwen3-ASR-0.6B-gguf/tree/e4e16599b900eb0cb36e524514756bb92eb092b7) | 1,032 (49.3%) | 2,393 (35.6%) | 68 | 95 | 163 / 258 |
| [App Parakeet v3](../Sources/DictationKit/Models.json) | 996 (47.6%) | 1,891 (28.1%) | 117 | 86 | 48 / 90 |
| [App Qwen 0.6B](../Sources/DictationKit/Models.json), 32 hints | 994 (47.5%) | 3,010 (44.8%) | 156 | 160 | 278 / 567 |
| [Nemotron 3.5](https://huggingface.co/handy-computer/nemotron-3.5-asr-streaming-0.6b-gguf/tree/53ce288f69326b415aeef030cfcb02a08a8096dd), batch | 619 (29.6%) | 2,551 (37.9%) | 182 | 128 | 165 / 263 |
| [Nemotron 3.5](https://huggingface.co/handy-computer/nemotron-3.5-asr-streaming-0.6b-gguf/tree/53ce288f69326b415aeef030cfcb02a08a8096dd), streaming | 616 (29.4%) | 2,556 (38.0%) | 180 | 125 | 299 / 490 |
| [GigaAM v3](https://huggingface.co/handy-computer/gigaam-v3-e2e-rnnt-gguf/tree/3efd5b39882ceadca5570a8fb9fa1a2c801d6d6d) | 441 (21.1%) | 2,420 (36.0%) | — | 44 | 25 / 38 |

The empty results are included in the edit counts. Unprompted MLX Qwen 0.6B returned two empty results. Each Nemotron configuration returned one. The best mixed row still had word errors on 238 of the 337 mixed clips. It kept every marked term on 189 of them.

### Does the English hint help on the same recordings?

| Mixed readings | Marked terms kept | Word edits |
| --- | ---: | ---: |
| First 60 | 321 / 363 | 114 / 1,234 |
| Next 100 | 595 / 649 | 167 / 1,996 |
| Last 177 | 967 / 1,081 | 324 / 3,496 |

With Multilingual v2, switching Auto to English gained 99 terms and lost 10. It reduced word edits on 79 clips and increased them on 50. A paired bootstrap sampled 337 clips with replacement 10,000 times, seed 20261214. The central 95% of differences ranged from **+3.04 to +5.57 percentage points** in exact terms and **−1.45 to −0.29 points** in WER. The units are this reader’s utterances. There is no speaker-level interval here.

Across three runs, English-conditioned v2 produced byte-identical text on all 477 files. The analogous repeats of v2 Auto and v4 covered 377 files each, including all 337 mixed ones, also with unchanged text.

English conditioning produced Latin characters in 12 of 70 Russian-only outputs, up from 1 on Auto. Latin text can be appropriate in Russian, so this is a diagnostic. An exploratory two-pass rule took the hinted result only if Auto contained a Latin word or the hint produced at least two. It kept 1,882 terms, made 607 mixed and 40 Russian-only edits, and produced Latin characters on two Russian-only clips. It requires two decodes and fresh validation.

Even using the reference to select the best full output for each clip from nine configurations would have kept 1,948 terms. Giving credit for any term found anywhere across those outputs would yield 1,962 (93.7%). Those nine were v2 Auto, v2 English, v4, both GGUF Whisper runs, app Whisper, both app Qwen 1.7B runs and Fluid. Neither reference-assisted number represents a runnable recognizer.

### Alphabet versus spelling

[ADR 0034](adr/0034-script-and-spelling.md) defines a second diagnostic motivated by [GigaAM’s evaluation](https://giga.chat/blog/en/posts/giga-am-v4). After tokenizing, 2,000 marks were entirely Latin letters. The remaining 93 included mixed-script endings and numbers. An aligned, consecutive Latin output passes the alphabet check even if it is the wrong word. The exact column uses the original consecutive-match rule on the same subset.

| Configuration | Aligned Latin / 2,000 | Exact / 2,000 |
| --- | ---: | ---: |
| Multilingual v2, English hint | 1,941 (97.05%) | 1,867 (93.35%) |
| Multilingual v2, Auto | 1,845 | 1,781 |
| GigaAM v4 | 1,863 | 1,777 |
| GGUF Whisper, 32 hints | 1,631 | 1,578 |
| App Whisper | 1,543 | 1,480 |
| App Qwen 1.7B | 1,381 | 1,313 |

Changing the edit alignment’s tie order left the 1,941 count unchanged. The method was checked on misspellings, deletions, repeated words, wrong alphabets, combining marks, mixed suffixes and multiword terms. Total edit counts matched the Swift scorer for every full run.

## English and streaming

The eight additional English configurations ran on the same 70 recordings. Russian is outside their intended coverage.

| Configuration | English edits / 1,445 | WER |
| --- | ---: | ---: |
| [Cohere Transcribe 2](https://huggingface.co/handy-computer/cohere-transcribe-2.0-gguf/tree/c5ee570b152bafdede71a08da15a10526d889209) | 41 | 2.8% |
| [Cohere Transcribe 2 Nano](https://huggingface.co/handy-computer/cohere-transcribe-2.0-nano-gguf/tree/e964315c3683c5c767418452ccce0819f455ac11) | 54 | 3.7% |
| [Parakeet Unified English](https://huggingface.co/handy-computer/parakeet-unified-en-0.6b-gguf/tree/7e948f21b7bdbac698d3318db9d350f1096f3b6c) | 56 | 3.9% |
| [Parakeet TDT v2](https://huggingface.co/handy-computer/parakeet-tdt-0.6b-v2-gguf/tree/07cee0616125a08ef619729bb47f40ef747e4bc4) | 62 | 4.3% |
| [Cohere Transcribe (English hint)](https://huggingface.co/handy-computer/cohere-transcribe-03-2026-gguf/tree/dfa4adebb64f3076b7b6b90b721275cc069cb421) | 67 | 4.6% |
| [Granite Speech 5.0 TurboCTC](https://huggingface.co/17slever17/granite-speech-5.0-470m-turboctc-multilingual-GGUF/tree/62f64d9d5ad35989b06caf199cafe7155944a22b) | 72 | 5.0% |
| [Underdog Bark 3.0 Pro](https://huggingface.co/joshthomasdev/underdog-bark-3.0-pro-gguf/tree/5c10586263806666c0a8b4905a3346a7c679803e) | 86 | 6.0% |
| [Underdog Bark 3.0 Clean](https://huggingface.co/joshthomasdev/underdog-bark-3.0-clean-gguf/tree/868701fd53d62c59d759ed1d79e095118f3fa7b9) | 115 | 8.0% |

Cohere 2 made the same 41 edits on Auto, with an explicit English hint, and with Auto plus word timestamps. The 1,424 time spans were present, positive, ordered, non-overlapping and inside the corresponding clip to within 1 ms. No hand-aligned reference was available to measure boundary accuracy.

Nemotron 3.5 received 100 ms chunks without wall-clock pacing. Of 477 clips, 476 produced interim text. First text appeared after a median 2.2 seconds of audio (p95 3.3). The finalize call took a median 28.7 ms (p95 40.8) after all samples had been fed. The full streaming pass retained 616 terms versus 619 in batch. The finalize time excludes microphone and UI latency.

## Four specialist languages

Each row compares **specialist / Whisper Turbo** on the same 20 recordings, both given the locale’s language hint. All 160 runs returned nonempty text. From the [Google FLEURS test files](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) (CC BY 4.0), take the first 20 numeric WAV names in SHA-256 filename order with 64,000–160,000 samples per locale. Use column three of the TSV. Lowercase, normalize to NFC, preserve combining marks attached to letters or digits and ignore punctuation. Grapheme edit distance removes spaces before segmentation.

| Language | Specialist | Words | Word edits | Graphemes | Grapheme edits |
| --- | --- | ---: | ---: | ---: | ---: |
| Norwegian | [NB-Whisper Medium](https://huggingface.co/NbAiLab/nb-whisper-medium/tree/0ed074d5985bd56ca4140159a9dbffbc3fb5117e) | 292 | 27 / 38 | 1,372 | 37 / 54 |
| Swedish | [KB-Whisper Medium](https://huggingface.co/KBLab/kb-whisper-medium/tree/0abe10b9d7f75d0902656e5c06c5c4d549604dc5) | 312 | 29 / 41 | 1,658 | 46 / 54 |
| Arabic (Egypt) | [QwenCleo-ASR](https://huggingface.co/reomar15/QwenCleo-ASR-transcribe-cpp-GGUF/tree/08c66976a0496e1e3f1a88965eea123631e634fa) | 283 | 68 / 59 | 1,349 | 109 / 91 |
| Hebrew | [ivrit.ai Whisper](https://huggingface.co/adolan/ivrit-whisper-large-v3-turbo-gguf/tree/a12befaff80add995ac6a8fe10cbb7f38438c7b5) | 309 | 59 / 83 | 1,417 | 131 / 168 |

These are small functional comparisons. The Egyptian locale’s read sentences do not establish conversational Egyptian Arabic performance. The outcomes do not justify adding any of these four models to an English–Russian app.

## Russian readings with Latin words

A separate test used additional Russian [FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd/data/ru_ru) readings with names, abbreviations and other Latin words. It includes 21 development and 175 training recordings covering 120 distinct texts. None of the audio hashes or complete reference strings overlaps the 477-file suite. These are public development and training files. A model may have seen them before. Multiple readings of the same text are related.

Take numeric WAVs shorter than 30 seconds with Cyrillic text and at least one qualifying token in TSV column three. Mark distinct all-Latin words of two or more letters per clip, excluding uppercase strings composed entirely of Roman numeral letters. Preserve the first capitalization of each. This includes words from several languages and does not imply that the speaker consciously switched to English. The uppercase column counts exact case-sensitive matches for the 67 ASCII all-capital tokens.

| Configuration | Exact / 441 | With case / 441 | Uppercase / 67 | Edits / 4,227 |
| --- | ---: | ---: | ---: | ---: |
| GigaAM Multilingual v2, English hint | 363 | 336 | 50 | 361 |
| Two-pass rule | 356 | 330 | 49 | 366 |
| GigaAM v4 | 284 | 274 | 46 | 369 |
| Whisper Turbo, 32 hints | 284 | 276 | 46 | 427 |
| Fluid Speech Pro | 264 | 258 | 45 | 430 |
| GigaAM Multilingual v2 | 259 | 244 | 42 | 346 |
| App Whisper Turbo | 258 | 237 | 39 | 604 |
| Whisper Turbo | 248 | 230 | 40 | 492 |
| App Qwen 1.7B, 32 hints | 240 | 231 | 43 | 669 |
| App Qwen 1.7B | 239 | 230 | 43 | 629 |
| GigaAM v3 | 119 | 115 | 24 | 663 |

The English hint recovered 108 terms that Auto missed and lost four. It made fewer errors on 53 recordings and more on 51. It also produced 188 distinct Latin words absent from the reference, counted once per word per recording, against 35 on Auto. This includes spelling variants. The exploratory two-pass rule preserved most of the gain but made slightly more edits than either v2 setting.

None of the 32 technical hints occurred in these references. The experimental MLX Qwen 1.7B context introduced 17 unspoken glossary matches here, despite producing none on the original 477. GGUF Whisper introduced none from that list. For a live test, check the spelling of the name and the rest of the sentence separately.

## Does higher weight precision help?

We repeated 477 standard clips plus 196 additional Russian readings at F16 for each listed configuration, keeping the decoder, language setting and revision fixed. The additional weights are 478,906,688 bytes for v4 and 1,554,223,552 bytes for v2. Each was checked against its conversion repository’s SHA-256 digest. Neither is required by the trial.

| Configuration | Exact terms Q8_0 → F16 | Mixed edits Q8_0 → F16 | Extra Russian set, exact Q8_0 → F16 |
| --- | ---: | ---: | ---: |
| [GigaAM v4](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/tree/442d9ac7b0e71f6db48ad8021600a51bf48509c8) | 1,787 → 1,788 | 708 → 702 | 284 → 280 |
| [Multilingual v2](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01), Auto | 1,794 → 1,793 | 662 → 662 | 259 → 258 |
| Multilingual v2, English hint | 1,883 → 1,884 | 605 → 605 | 363 → 362 |

The larger v2 file with the English hint recovered one more marked term on the standard set and one fewer on the additional set. Its median mixed decode took 53 ms at both precisions. The [live trial](LIVE-TRIAL.md) stays on Q8_0.

## Vocabulary and false insertions

For each of two gap settings (0 or 100 ms), the local Samantha and Milena voices produced 120 tests. The 72 positive tests place one of 24 English technical terms at the start, middle or end of a Russian phrase. There are also 24 similar-sounding alternatives and 24 English or Russian controls. The list contains the 24 targets and eight distractors. These are assembled synthetic clips, so multiple tests share the same pronounced name.

Each cell is **exact out of 72 (including correct case)**. For example, 61 (57) means 61 exact after normalizing case and 57 with the intended capitalization. The unprompted rows use the same audio. GGUF Whisper got a comma-separated prompt, GGUF Qwen and Parakeet received the runtime vocabulary field, and the experimental MLX Qwen path received space-separated context. No learned aliases, screen words or post-decode replacements were used.

| Decoder | 0 ms, none | 0 ms, glossary | 100 ms, none | 100 ms, glossary |
| --- | ---: | ---: | ---: | ---: |
| Whisper Turbo | 38 (32) | 61 (57) | 33 (24) | 67 (62) |
| App Qwen 1.7B | 17 (15) | 49 (41) | 38 (23) | 51 (38) |
| App Qwen 0.6B | 18 (11) | 32 (29) | 21 (9) | 46 (34) |
| Qwen3-ASR 1.7B | 16 (13) | 41 (38) | 21 (18) | 49 (44) |
| Qwen3-ASR 0.6B | 25 (16) | 41 (36) | 26 (15) | 44 (38) |
| Fluid Speech Pro | 17 (15) | 26 (25) | 18 (14) | 27 (25) |
| Parakeet TDT v3 | 4 (3) | 6 (6) | 5 (4) | 7 (7) |

For comparison, unprompted app Whisper retained 37 and 50 terms with the two gaps. English-conditioned Multilingual v2 got 47 and 44. With 32 unrelated words, GGUF Whisper got 44 and 43, and MLX Qwen 1.7B got 13 and 29. The gain from the relevant vocabulary exceeds this control on these synthetic names.

**Echoes matter.** Prompted MLX Qwen 0.6B produced unspoken list entries on 4 of 120 zero-gap clips (109 extra term matches) and 13 of 120 paused clips (358). Every affected clip contained at least eight unspoken entries. It also added 129 unspoken entries across five of the 477 human clips. Its higher synthetic hit rate would overstate its practical value. On the 240 synthetic clips and the original 477 recordings, the technical list produced no such insertions with GGUF Whisper or MLX Qwen 1.7B. Qwen 1.7B did add entries on the [extra Russian readings](#russian-readings-with-latin-words). Those observations cover only the supplied terms.

### Does a relevant list help on human readings?

None of the 32 technical items was a marked term on the 337 readings. Yet GGUF Whisper gained 255 terms and lost 25 with the prompt. It made fewer edits on 84 clips and more on 42. This improvement cannot be attributed to retrieving the supplied names. MLX Qwen 1.7B gained only 14 terms overall and produced 35 more mixed word edits.

For a separate test, take the 32 most frequent marked strings of at least three characters in the first 160 mixed readings, breaking ties alphabetically. Apply that frozen list to the remaining 177. It covers 75 of their 1,081 marks. The last column counts newly produced list items absent from both the reference and the unprompted output. All four rows use the same 75 marks and check the same 32 frequent strings for insertions.

| GGUF Whisper prompt | Covered / 75 | All / 1,081 | Edits / 3,496 | New unspoken matches (clips) |
| --- | ---: | ---: | ---: | ---: |
| None | 54 | 663 | 703 | 0 |
| Technical | 65 | 810 | 607 | 8 (6) |
| Unrelated control | 65 | 787 | 590 | 5 (4) |
| Frequent strings | 70 | 836 | 653 | 20 (11) |

The frequent list increased Whisper’s covered hits by 16 and introduced 20 new unspoken matches. MLX Qwen 1.7B stayed at 59 of 75 and introduced 10 on seven clips. A visible, removable list with an echo check should be tested before any automatic behavior. See [the vocabulary proposal](adr/0035-glossary-scope.md).

One of the 177 recordings produced different text across repeated runs of the frequent list. In three runs each of the original and rebuilt probes, the other 176 outputs stayed identical. The six runs kept 835–837 marked terms, including 70–71 covered terms, with 651–656 word edits and 19–20 new unspoken matches. The table preserves the first run. The variation occurred with both builds and identical audio and prompt bytes.

## Pauses and language restrictions

For an isolated pause experiment, the same [phrase detector](adr/0027-speech-context.md) used for app Parakeet segmented the input before the experimental decoder. The probe joined the results in order with spaces. The controls used whole clips.

| Configuration | Mixed terms, whole → split | Mixed edits, whole → split |
| --- | ---: | ---: |
| Multilingual v2, English hint | 1,883 → 1,875 | 605 → 776 |
| Multilingual v2, Auto | 1,794 → 1,770 | 662 → 795 |
| GigaAM v4 | 1,787 → 1,758 | 708 → 813 |
| GGUF Whisper, 32 hints | 1,589 → 1,587 | 1,135 → 1,240 |

On the separate [five-second synthetic fixtures](BENCHMARKS.md#natural-with-100-ms-inserted-silence-at-language-changes), there were 30 transitions in each direction. With an inserted 100 ms gap, whole-file v4 kept 9 English and 28 Russian second phrases. Multilingual v2 Auto kept 14 and 28. The English hint kept 26 and 28. Splitting gave all three 30 and 28. The current app Qwen 1.7B kept all 60 here. This contrast with the human readings supports testing natural pauses separately from clean silence.

Restricting the languages to English and Russian on the first 100 recordings left mixed exact counts unchanged for GGUF Whisper, Fluid, Parakeet v3, Qwen 1.7B and Nemotron batch. Qwen 0.6B fell from 176 to 166 out of 363 with five reported fallback events. For models supporting fallback, the probe started with English and reused the most recent confident choice from that run. This check exercises the [development feature’s runtime option](https://github.com/anomalyco/hex/blob/81d94a4667b7e5f4c7ecf21b03d830afbaf5daa7/src/transcription/auto_languages.rs). It cannot establish the effect of a person’s language history.

## Reproduction checks

The local archive is `/Volumes/<drive>/models/Dictation Research/2026-12-14`. Its `evidence/method/README.md` describes how to rebuild the probes, retrieve the public inputs and reproduce the comparisons. For the original study, extract `earlier-build/before-gigaam/benchmark-source.tar.gz` into an empty directory, run `make bench` there and use that directory as `project` in the procedure. The trial uses the earlier decoder. The current production comparison is under `verification/GigaAM`. The archive includes model hashes, the analysis programs and aggregate scores. It excludes the public evaluation recordings and their reference and output text.

The rebuilt input pipeline verified 18 source hashes and regenerated 1,193 byte-identical WAV files across 13 sets. The replay checks the manifest contents, order and waveform bytes for each set and 1,502 derived segments. Rescoring all 28,227 original entries in 254 batches reproduced the aggregates. These entries include repeated conditions on the same material.

Separately, fresh recognition for 45 batches covered all 25 research files and the four MLX recognizers. Of 3,460 outputs, 3,459 matched exactly. The one Whisper difference described above triggered the strict score check. See `evidence/replay-checks.jsonl` and `evidence/whisper-repeats.jsonl`. A changed score returns a failing status even when other batches succeed.

## Trial verification

The [same-clip trial](LIVE-TRIAL.md) ran seven synthetic phrases through all four comparison modes (105 result rows), then 15 results through the packaged sample check with outbound IP denied. In a separate stress test each of the four reference models ran eight complete six-row comparisons on the same sample. Each run reproduced its outputs. Peak process footprints were 3.26 GB for Whisper, 3.57 GB for Qwen 1.7B, 3.84 GB for Parakeet and 2.62 GB for Qwen 0.6B. Switching among all four in one test process peaked at 7.83 GB. These include the trial harness and multiple recognizers. They are distinct from the menu bar app’s idle footprint.

[Validation](VALIDATION.md) covers the production build and onboarding. All research results here use public or generated speech. They do not attest to the user’s microphone, personal accent, macOS permissions or cross-app delivery.
