# Dictation benchmarks on Apple M5 Max

See [GigaAM-Dev and experimental 10K](GIGAAM-DEV.md) for Russian developer prompts, IT podcasts and full Russian and English test sets. The earlier [Hex model study](HEX-REVIEW.md), [additional measurements](HEX-MEASUREMENTS.md) and [same-recording trial](LIVE-TRIAL.md) cover the other candidates. The app results below use the production engines.

**For English and Russian in the same sentence, start with GigaAM Multilingual v2.** Choose **Select GigaAM** in **Speech** or **AI Models**. Keep **Multilingual** for general use. Try the **English** hint for English names and technical terms inside Russian. Qwen3-ASR 1.7B remains the initial selection. The 95% switched-term target is still open.

The [ZvuKey comparison](ZVUKEY.md) separates complete language switches from short technical terms. It also tests a Russian punctuation pass on top of Natural.

Measured on 2026-12-14 on a 64 GB M5 Max running macOS 27.0.1. The native Release build used Xcode 27.2, Swift 6.4.2, the [pinned dependency graph](../Dependencies.resolved) and the [pinned model revisions](../Sources/DictationKit/Models.json) on the external drive. Apple Speech English was installed and ready. Russian was unavailable. Apple Intelligence was ready for English and reported no Russian support.

## Multilingual recommendation

We ran the [main app’s recognizers](../Sources/Engines/LocalEngines.swift) on the same 477 [public recordings](#public-recordings-and-attribution) with Natural formatting and outbound IP connections blocked. The mixed set has 337 scripted Russian sentences with English terms, all read by one person. The other 140 recordings are evenly split between English and Russian. Lower word error rate (WER) is better. The last two columns count word edits in the single-language recordings.

| Speech model and hint | English terms retained / 2,093 | Mixed WER | English edits / 1,445 | Russian edits / 1,092 |
| --- | ---: | ---: | ---: | ---: |
| GigaAM Multilingual v2 · Multilingual | 1,794 (85.7%) | 9.8% | 60 | 36 |
| GigaAM Multilingual v2 · English | 1,883 (90.0%) | 9.0% | 59 | 49 |
| GigaAM Multilingual v2 · Russian | 1,412 (67.5%) | 16.1% | 62 | 37 |
| Whisper Large v3 Turbo | 1,492 (71.3%) | 20.1% | 69 | 61 |
| Qwen3-ASR 1.7B | 1,323 (63.2%) | 30.9% | 56 | 62 |
| Qwen3-ASR 0.6B | 1,082 (51.7%) | 40.5% | 105 | 156 |
| Parakeet TDT v3 | 996 (47.6%) | 28.1% | 117 | 86 |

GigaAM made 662 word edits in 6,726 mixed words without a hint. English reduced that to 605 and kept 89 additional terms, at a cost of 13 additional errors on Russian speech. Try [the same phrase in Practice](LIVE-TRIAL.md#1-check-the-main-app) with both settings. Term retention measures the spelling of marked words. A listener can hear a missed or added word elsewhere in the sentence even when that score is perfect. All three passes per GigaAM setting produced identical edit and term counts on the public files and on the long sequences below.

The [model card](https://huggingface.co/ai-sage/GigaAM-Multilingual-v2) lists 21 languages. Multilingual sends no language hint and reports no detected language. The app uses the [Q8_0 revision](../Sources/DictationKit/Models.json) with the [static decoder](adr/0037-static-gigaam-runtime.md). In a small additional check, it transcribed one generated sentence exactly in each of German, Spanish, French, Italian, Dutch and Romanian, with errors in Polish and Portuguese. The recommendation rests on the English–Russian recordings. Speech in other language pairs, spontaneous conversation and individual accents need their own checks.

### Long recordings

We also constructed 69 sequences over 25 seconds and up to one minute from four public recordings each. Of these, 24 went English, Russian, mixed, mixed and 23 used four mixed readings, with 350 ms of silence between recordings. The other 22 went mixed, English, mixed, Russian without added silence. The scorer counted a distinct English term once per sequence. The same readers and recordings occur in the short comparison. These controls helped choose the [pause thresholds](adr/0038-gigaam-long-recordings.md).

| Language hint | Decoder input | Edits / 5,488 | WER | Terms / 1,172 |
| --- | --- | ---: | ---: | ---: |
| Multilingual | One session | 1,995 | 36.4% | 763 |
| Multilingual | Fresh sessions at pauses | 671 | 12.2% | 999 |
| English | One session | 1,672 | 30.5% | 853 |
| English | Fresh sessions at pauses | 548 | 10.0% | 1,054 |

When there is no suitable pause, the decoder handles the full input. The long-recording change preserved the mixed scores on the original 337 readings. It also recovered all eight repetitions of “Friday” on a synthetic one-minute control where the single session produced only one. Only the English hint retained all eight occurrences of “pull request” there.

## Keyboard language comparison

**Choose TinyASR or Whisper Large v3 Turbo to follow English, Russian and Ukrainian keyboards.** TinyASR is a 39.2 MB download and had the fewest Ukrainian errors in this comparison. Whisper made fewer English and Russian errors. Use the [recording bar](../README.md#follow-your-keyboard) to correct the hint before you stop. For Russian with English technical terms, try the [GigaAM English hint](PROFILE-ACCURACY.md).

We replayed all 2,172 test recordings from [Google FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)) on an M5 Max on December 29, 2026. The table shows word errors divided by reference words, so lower is better. A matching hint assumes the keyboard matches the speaker. These are single-language readings with known labels.

| Model and mode | English · 647 clips | Russian · 775 clips | Ukrainian · 750 clips |
| --- | ---: | ---: | ---: |
| Whisper Large v3 Turbo · Auto with pauses | 5.79% | 7.44% | 8.37% |
| Whisper · Auto without pauses | 4.91% | 5.40% | 7.34% |
| Whisper · matching hint | 4.93% | 5.36% | 7.20% |
| GigaAM Multilingual v2 · Multilingual | 5.22% | 3.88% | — |
| GigaAM Multilingual v2 · matching hint | 5.22% | 4.05% | — |
| Qwen3-ASR 1.7B · Auto with pauses | 4.40% | 7.86% | — |
| Qwen3-ASR 1.7B · matching hint | 4.01% | 6.98% | — |
| Qwen3-ASR 0.6B · Auto with pauses | 6.93% | 18.58% | — |
| Qwen3-ASR 0.6B · matching hint | 5.57% | 14.17% | — |
| Parakeet TDT v3 · Auto with pauses | 7.82% | 9.66% | 7.59% |
| Parakeet · Auto without pauses | 5.41% | 6.54% | 6.82% |
| TinyASR · matching hint | 8.23% | 6.75% | 6.60% |
| TinyASR · Auto with TinyLID | 8.23% | 8.23% | 6.64% |

In Whisper, an explicit language turns off pause splitting. That accounted for most of the improvement. The Ukrainian test had 1,203 word edits with pauses, 1,055 without pauses and 1,035 with the Ukrainian hint. English had four more edits with a hint than without one.

For English alone, Qwen3-ASR 1.7B with the English hint had the lowest error rate here, with 584 edits in 14,573 words. For ordinary Russian, GigaAM Multilingual made 586 edits against 611 with a Russian hint. GigaAM Multilingual and both Qwen models offer English and Russian hints only.

If you want automatic recognition in all three languages, [Parakeet TDT v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) is another option. For these readings it worked best with **Detect language after pauses** off. The [Parakeet decoder](adr/0021-language-choice.md) ignores language hints. It has no language selector.

### What if the keyboard is wrong?

We took the first 70 recordings per language with fewer than 480,000 samples each, using the filename order below. We reran Whisper on the same audio with each explicit language. These are word edits. Insertions can bring that number above the total words spoken.

| Speech | Auto without pauses | English selected | Russian selected | Ukrainian selected |
| --- | ---: | ---: | ---: | ---: |
| English · 1,525 words | 71 | 71 | 866 | 1,085 |
| Russian · 1,258 words | 46 | 1,774 | 45 | 809 |
| Ukrainian · 1,423 words | 108 | 2,155 | 1,117 | 100 |

Check the highlighted language before you stop. If your keyboard is set to Russian and you’re speaking Ukrainian, click **UK** on the recording bar. The keyboard symbol stays on **RU** so you can see where the first choice came from.

### TinyASR

[Telegram’s English, Russian and Ukrainian pack](https://huggingface.co/TelegramMessenger/TinyASR/tree/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models) is available under **AI Models → Compare…** starting in version 0.5.0. The 39.2 MB download includes Silero voice detection and TinyLID. The [file decoder](https://github.com/dkaraush/tinyasr/blob/c2e03f26442ab2e4b9e14c3919a85eede2f86d84/include/tinyasr.h) uses one language for the whole clip. Choose a fixed language when you can, particularly for short Russian phrases.

On December 30 we repeated both TinyASR rows using the app’s Release `DictationBench` on the same M5 Max. Both passes reproduced all six edit totals from the original Swift experiment. The table shows the first pass, with one timed run per recording after a separate warmup. Times cover recognition and Natural formatting. Total elapsed time depends on hardware and other work on the Mac.

| Language | Matching hint · edits | Auto · edits | Matching hint · median / p95 | Auto · median / p95 |
| --- | ---: | ---: | ---: | ---: |
| English | 1,200 | 1,200 | 53 / 103 ms | 70 / 133 ms |
| Russian | 1,019 | 1,243 | 62 / 122 ms | 81 / 158 ms |
| Ukrainian | 948 | 954 | 63 / 123 ms | 92 / 181 ms |

Ukrainian was the strongest case for TinyASR, with 948 edits against Whisper’s 1,035 with a hint. TinyLID correctly identified 2,153 of 2,172 recordings when restricted to the three candidate languages. It picked Ukrainian for 18 Russian clips and Russian for one Ukrainian clip. Those 18 mistakes added 224 word errors to Russian. On [337 mixed readings by one speaker](#public-recordings-and-attribution), TinyASR in Russian mode retained 1,117 of 2,093 English terms. GigaAM Multilingual with the English hint retained 1,883.

#### How much did repeated sentences matter?

The 750 Ukrainian clips cover 329 distinct prompts. Taking just the first recording of each prompt in filename hash order left 6,423 words. TinyASR made 431 edits, Parakeet without pause splitting made 484 and Whisper with a Ukrainian hint made 488. Across all 750 recordings, TinyASR had fewer edits than Whisper on 199 clips, tied on 389 and had more on 162.

The gap with Parakeet is small. We drew 329 prompt IDs with replacement 10,000 times, keeping all recordings of a prompt together. We computed each model’s total edits divided by the draw’s word count and subtracted TinyASR’s error rate. The middle 95% of the differences ranged from −0.33 to +0.79 percentage points for Parakeet and +0.11 to +1.12 for Whisper with the Ukrainian hint. This measures sensitivity to the prompts in this dataset. The strongest reason to try TinyASR is the small download.

### Repeat the language comparison

Use the test splits for `en_us`, `ru_ru` and `uk_ua` in the FLEURS revision above. Sort each split by SHA-256 of the WAV filename. Use the third TSV column for the reference, no marked terms, and one [manifest](../Sources/DictationKit/STATE.md) per language. Use `schema_version` 3 for `uk` and 2 for the others. The [scorer](../Sources/DictationKit/Evaluation.swift) lowercases words and splits at characters other than letters and digits. That gives 14,573 English, 15,098 Russian and 14,371 Ukrainian words. Other benchmarks may normalize numbers and punctuation differently.

After [building the benchmark](#how-to-repeat-the-tests) and downloading Whisper, run these commands with the path to your manifest. Substitute `en` or `ru` in the last command for the other languages.

```sh
bench=.build/Xcode/Build/Products/Release/DictationBench
manifest=/path/to/uk_ua/test/manifest.json
"$bench" phrases whisper "$manifest"
"$bench" evaluate whisper "$manifest"
"$bench" probe whisper "$manifest" uk
```

For Parakeet, run the first two benchmark commands with `parakeet` in place of `whisper`. For a Russian or English manifest, use `phrases` and `probe` with `qwen17` or `qwen06`, and `evaluate` and `probe` with `gigaam`. The `probe` command needs a final language argument, for example `"$bench" probe qwen17 "$manifest" ru` for Russian.

To repeat the TinyASR rows, install the pack once. Run `evaluate` for automatic detection and `probe` with the matching language code. The app and benchmark share the [recognizer](../Sources/Engines/TinyASRRecognizer.swift). It uses four threads, beam width four and one-second blocks of 16 kHz mono audio. TinyLID runs only for Auto, with the candidates `en,ru,uk`. Both rows use Natural formatting, with no vocabulary or text model. Empty recognition counts as a complete miss.

```sh
swift run model-tool install tinyasr
swift run model-tool verify tinyasr
"$bench" evaluate tinyasr "$manifest"
"$bench" probe tinyasr "$manifest" uk
```

## Personal vocabulary

The [profile and spelling replay](PROFILE-ACCURACY.md) compares four model settings, both language directions and the cost of ambiguous aliases. It reproduces the 90.0% mixed reading result and tests how well corrections transfer to three additional synthetic voices.

[The spelling comparison](VOCABULARY.md#what-changed-in-the-benchmark) holds the recognized words fixed and measures a user-entered list after recognition. GigaAM Multilingual improved from 99 to 208 exact spellings out of 432 on three synthetic English voices in Russian context. Read the per-voice results and controls separately from human speech.

## Earlier human read speech comparisons

The first 100 clips include 20 English (272 words), 20 Russian (185 words) and 60 mixed (1,234 words). The mixed clips have a median duration of 9.57 seconds. Each row shows word error rate (WER) for the three groups separately. The last column counts marked English terms retained in the mixed clips. Apple Speech English is a single-locale control. Its Russian error rate can exceed 100% when extra words are inserted.

| Recognizer | English WER | Russian WER | Mixed WER | Terms out of 363 |
| --- | ---: | ---: | ---: | ---: |
| Qwen3-ASR 1.7B | 3.3% | 9.2% | 30.3% | 233 |
| Qwen3-ASR 0.6B | 5.1% | 16.2% | 40.4% | 171 |
| Parakeet TDT v3 | 2.6% | 8.1% | 28.1% | 153 |
| Whisper Large v3 Turbo | 4.0% | 7.6% | 22.4% | 233 |
| Apple Speech English | 8.8% | 110.8% | 84.0% | 290 |

On a separate 50 English and 50 Russian recordings, Qwen 1.7B made 47 edits in 1,173 English words and 45 in 907 Russian words. That is 92 edits in 2,080 words (4.4%). The median duration was 10.42 seconds.

### English inside Russian sentences

The following sets contain different files from one speaker. The primary and second sets informed the pause and language decisions. We reserved the final 177 recordings until after that choice. The reader, direction of switching and scripted prompts limit generalization. No personal microphone audio was used.

| Read set | Median duration | Qwen 1.7B retained | Qwen WER | Whisper retained | Whisper WER |
| --- | ---: | ---: | ---: | ---: | ---: |
| Primary, 60 | 9.57 s | 233/363 (64.2%) | 30.3% | 233/363 (64.2%) | 22.4% |
| Second, 100 | 8.76 s | 430/649 (66.3%) | 30.1% | 490/649 (75.5%) | 19.1% |
| Final, 177 | 9.48 s | 660/1,081 (61.1%) | 31.5% | 769/1,081 (71.1%) | 19.9% |
| All 337 | 9.30 s | 1,323/2,093 (63.2%) | 30.9% | 1,492/2,093 (71.3%) | 20.1% |

WER is the number of token insertions, substitutions and deletions divided by the number of reference tokens. The [scorer](../Sources/DictationKit/Evaluation.swift) lowercases and splits on characters other than letters and numbers. A marked term counts once if all its tokens appear in order and contiguously in the original script anywhere in the output. A transcription can use the right script and still miss an exact term. English-only speech recognition can retain an English term while losing the surrounding Russian. Evaluate the two measures together.

### Decoder choice

The original 80 ms low-energy split produced 287 segments from 60 mixed recordings. Qwen made 536 word edits and kept 193 terms. With the [current rule](adr/0027-speech-context.md), it made 374 edits and retained 233. An uninterrupted decode with the experimental `Mixed` prefix gave 351 edits and 238 terms. On the second set the current rule kept 430 terms against 429 for that uninterrupted variant. Very short pauses still help when there is true silence between phrases.

The [signal check](adr/0029-signal-check.md) runs before choosing an engine. A generated 50 ms tap previously produced a word in Whisper. Quiet noise produced unrelated text in Qwen. All seven engine choices now return the silence error for digital silence, one impulse, a 50 ms tap, a short key-like sound, two levels of steady noise and a low hum. Qwen 1.7B and Whisper each recognized both one-word controls. This check can miss changing background sounds.

The human comparison used three passes per recognizer and set with the selected decoding parameters. The subsequent signal check accepted all 477 human and 300 generated recordings. A final pass through the Release executable reproduced the word errors and term counts in all ten human comparisons, covering 1,154 file evaluations. The five-second measurements below include the signal check.

## Five-second latency and memory

The default Natural pipeline took **155–159 ms** across the three warm medians, below the 300 ms target. The default recognizer with Clean and automatic editing took **198–201 ms** on the disfluency set, below 800 ms. A range shows the lowest and highest result across three separate runs of 100 clips. Each run loaded the models, evaluated one clip to warm up and then measured all 100 clips. Warmup includes initial verification, loading and one inference.

### Natural with 100 ms inserted silence at language changes

| Recognizer | Median ms | p95 ms | Warmup s | Peak GB | Edits / 464 words | Phrases retained |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GigaAM Multilingual v2 · Multilingual | 36–38 | 37–43 | 0.59–0.61 | 1.89 | 52 | 42/60 |
| GigaAM Multilingual v2 · English | 36–37 | 37–41 | 0.56–0.60 | 1.89 | 9 | 54/60 |
| GigaAM Multilingual v2 · Russian | 36–39 | 40–43 | 0.57–0.62 | 1.90 | 246 | 28/60 |
| Qwen3-ASR 1.7B | 155–159 | 176–182 | 0.98–1.00 | 3.18 | 3 | 60/60 |
| Qwen3-ASR 0.6B | 131–136 | 149–158 | 0.58–0.60 | 2.07 | 2 | 60/60 |
| Parakeet TDT v3 | 29 | 31–32 | 0.72–0.74 | 2.94 | 8 | 59/60 |
| Whisper Large v3 Turbo | 115–116 | 120–125 | 0.88–0.90 | 3.03 | 8 | 57/60 |
| Apple Speech English | 66–70 | 78–84 | 0.12–0.13 | see below | 234 | 27/60 |

The synthetic test counts the whole phrase after each switch. Qwen 1.7B kept all 60 phrases with the fixed pause. Without inserted silence, it kept **42/60**, with 116 edits and warm medians of 75–77 ms. GigaAM in Multilingual mode kept **43/60** without inserted silence, with 51 edits and warm medians of 36–42 ms. For short phrases separated by clear pauses, try Qwen. For English words within a Russian sentence, [the human readings](#multilingual-recommendation) favor GigaAM.

Timing starts after audio conversion and ends after formatting. It excludes file reads, microphone start and stop, and insertion. Percentile 95 uses the 95th sorted measurement in each set of 100. Peak GB is the largest process footprint in decimal gigabytes reported by `/usr/bin/time -l` over three runs, including setup. Every open speech model stayed under 4 GB here. [Loading Parakeet in BF16](adr/0022-parakeet-bfloat16.md) removed the observed 6.53 GB startup peak. Apple system processes can own memory outside this measurement, so the Apple total is unknown.

### Clean and the independent text engines

The combined run includes spoken fillers and repeated words. The comparison uses Natural on the same recordings. Both use Qwen3-ASR 1.7B. The references omit the disfluencies.

| Style | Median ms | p95 ms | Peak GB | Edits / 464 words | Phrases retained |
| --- | ---: | ---: | ---: | ---: | ---: |
| Natural | 169–177 | 188–209 | 2.99 | 178 | 59/60 |
| Clean, automatic | 198–201 | 389–400 | 3.99 | 81 | 59/60 |

Each Clean pass produced 81 approvals, 1 decline and 18 cases with no proposed edit. Apple reviewed 12 proposals and Qwen reviewed 70. No case needed the unavailable-editor fallback. On the 81 approved cases the full pipeline had a median of 203–204 ms. Recognition sometimes turned a hesitation into an ordinary word. [The cleanup policy](adr/0019-cleanup-approval.md) keeps ambiguous wording.

On the same generated disfluency prompts, GigaAM in Multilingual mode made 197 word edits with Natural and 118 with Clean and automatic editing. Both kept 38 of 60 switched phrases. Warm Clean medians were 60–62 ms and p95 was 343–355 ms. Peak process footprint was 2.84 GB. Each pass had 10 Apple approvals, 69 Qwen approvals and 21 unchanged outputs. The unavailable-editor fallback count was zero.

For text-only measurements, add `um ` to every reference and disable fallback to other engines. Approved medians exclude fast returns for unsupported languages.

| Processor | Approved per run | Original input returned | Median for approvals |
| --- | ---: | ---: | ---: |
| Apple Intelligence | 20/100 | 80 | 300–305 ms |
| Qwen3 1.7B | 100/100 | 0 | 21 ms |

On a separate text-only case using the [plan’s bilingual example](APP-PLAN.md) with the same added filler, Qwen approved the bounded deletion and Apple returned the unedited input. Both kept all four marked terms on three passes. Only the local proposed edit can become output. Model-generated prose is never inserted. The disabled, preparing and unsupported Apple states are covered by policy tests. The Mac’s Apple Intelligence setting was left unchanged.

## Background noise and delivery

On 2026-12-23 we ran the Release build from Xcode 27.3 on the same Mac with outbound IP blocked. We used 100 five-second generated clips with a 100 ms language gap. Each pass included 20 English, 20 Russian and 60 mixed clips. The two noisy copies use a 10 dB signal-to-noise ratio across each whole clip, including silent padding. One uses seeded low-pass filtered noise. The other adds a 167 Hz sine wave. The [generator](../Sources/Bench/NoiseFixtures.swift) rejects clipping. Repeating it produced 200 byte-identical audio files and two identical manifests.

Each cell gives **clean / filtered noise / hum**. We ran all seven open models, including all three language settings for Multilingual v2. Three passes of those nine configurations across three conditions produced 8,100 measured transcriptions. The edit and term counts repeated exactly. The final column gives the range of warm p95 values across those passes. Qwen, Parakeet and Whisper use the app’s pause detection.

| Model | Word edits per 464 words ↓ | Mixed terms retained per 60 ↑ | Recognition p95 (ms) |
| --- | ---: | ---: | ---: |
| Qwen3-ASR 1.7B | 3 / 72 / 82 | 60 / 49 / 49 | 191.7–208.8 / 109.0–119.1 / 106.2–108.3 |
| Qwen3-ASR 0.6B | 2 / 145 / 123 | 60 / 39 / 42 | 129.8–131.1 / 124.6–131.6 / 135.0–139.3 |
| Parakeet v3 | 8 / 78 / 75 | 59 / 45 / 45 | 44.7–51.9 / 29.1–30.3 / 29.2–37.2 |
| Whisper Large v3 Turbo | 8 / 151 / 97 | 57 / 36 / 43 | 125.6–129.8 / 70.9–73.0 / 74.6–74.8 |
| GigaAM Multilingual v2, Multilingual | 52 / 111 / 58 | 42 / 36 / 42 | 36.1–36.2 / 35.9–36.2 / 36.1–36.3 |
| GigaAM Multilingual v2, English hint | 9 / 19 / 14 | 54 / 51 / 53 | 36.2–36.6 / 36.3–36.4 / 36.2–36.3 |
| GigaAM Multilingual v2, Russian hint | 246 / 258 / 254 | 28 / 28 / 28 | 36.0–36.3 / 35.9–36.4 / 36.2–36.3 |
| GigaAM-Dev | 153 / 156 / 157 | 29 / 28 / 28 | 24.9–25.9 / 22.9–23.8 / 23.6–25.2 |
| GigaAM-Dev 10K (Experimental) | 131 / 158 / 150 | 33 / 28 / 33 | 23.3–25.9 / 23.3–24.6 / 25.3–25.7 |

Both Qwen sizes retained every marked term on the clean set. With the two noises, GigaAM Multilingual v2 with the English hint made 33 edits across 928 words and kept 104 of 120 marked terms. The default Qwen 1.7B made 154 edits and kept 98 terms. These results favor trying the English hint for this mix of short phrases. They cannot establish an overall winner for spontaneous speech or [Russian developer prompts](GIGAAM-DEV.md). The timings exclude delivery. Faster recognition on noisy input often came with more errors.

We also tried making extra cuts at quieter boundaries. On the [337 human readings](#public-recordings-and-attribution) with two kinds of noise, this increased Parakeet word error from 26.03% to 27.13%. Six cases improved, 48 got worse and 620 tied. That earlier experiment scaled both signals together when needed to avoid clipping. We kept the production pause detector and the existing model choices.

[Skyfall's staged voice measurements](https://github.com/PycKamil/skyfall/blob/926fe972dab926783cc3f13ca1032b00e2bbbba0/bench/voice/E2E.md#L1-L12) inspired our [delivery test](adr/0073-delivery-and-noise-benchmarks.md). It starts at a simulated shortcut release with the audio already in memory. It runs the warm recognizer and uses direct Accessibility insertion into the benchmark's own AppKit window. Before timing anything, the test changes the focused field and requires both fields to stay empty. The JSON separates recognition, insertion and release through confirmation. Inspect the missed, duplicate, wrong-target and unconfirmed counts alongside the median and p95. Only exact, confirmed single insertions count toward delivery times. The test excludes a physical keyboard, microphone shutdown, paste and the behavior of third-party apps.

### Confirmed insertion

All 2,100 attempts delivered the exact recognizer output once. There were no misses, duplicates, wrong targets or unconfirmed writes. All 21 runs blocked the deliberate field switch. This comparison measures how fast the recognized words reach the test field. See the [noise comparison](#background-noise-and-delivery) for word accuracy.

Each row gives the range across three passes of the 100 clean clips. Times are in milliseconds. The medians for each stage and for the full interval are calculated independently.

| Speech model | Recognition median | Insertion median | Release to confirmation median | Release to confirmation p95 |
|---|---:|---:|---:|---:|
| Qwen3-ASR 1.7B | 142.4–153.7 | 0.43–0.45 | 142.8–154.1 | 159.8–174.7 |
| Qwen3-ASR 0.6B | 120.7–124.2 | 0.41–0.42 | 121.1–124.7 | 141.9–144.8 |
| Parakeet TDT v3 | 28.5–28.9 | 0.39–0.43 | 28.8–29.3 | 31.1–32.9 |
| Whisper Large v3 Turbo | 113.9–115.7 | 0.41–0.43 | 114.3–116.1 | 121.3–129.3 |
| GigaAM Multilingual v2, Multilingual | 35.7–36.7 | 0.34–0.43 | 36.1–37.2 | 37.3–38.2 |
| GigaAM-Dev | 16.3–17.0 | 0.28–0.38 | 16.5–17.3 | 17.2–18.2 |
| GigaAM-Dev 10K (Experimental) | 16.0–16.3 | 0.25–0.31 | 16.3–16.6 | 16.9–18.1 |

## Feedback and idle use

- `DictationBench feedback` opened the real nonactivating panel in three Release processes. The first committed frame took 24.7, 22.5 and 22.1 ms. The foreground PID and key window stayed the same. This is below the 100 ms panel target. It excludes physical shortcut delivery, Accessibility inspection and microphone startup.
- With the default model loaded, `top -l 31 -s 1 -pid "$pid" -stats pid,cpu,mem,threads,time` reported 0.0% CPU and 1,632M memory over all 30 one-second intervals after the first sample. That is below the 1% idle target at the tool’s precision. This was an earlier local app build, before the final entitlement and signal checks.
- The final signed app launched. A fresh signature can require renewed consent for access to the external drive. Only the owner of the Mac can complete the system prompts. See the [manual validation matrix](VALIDATION.md) for live acceptance.

## How to repeat the tests

Use the [build prerequisites](../README.md) and install the matching revisions from the [catalog](../Sources/DictationKit/Models.json) first. Keep the app and benchmark on the same model folder. The Apple adapters check the current Mac. Unsupported engines return a specific error. On a new Mac, install Apple Speech in Storage if it is offered.

```sh
make bench
bench=".build/Xcode/Build/Products/Release/DictationBench"
"$bench" status
root=$(mktemp -d)
"$bench" fixtures "$root/paused" 100
"$bench" fixtures "$root/connected" 0
"$bench" disfluencies "$root/filled" 100
```

Each command creates a new set of 100 five-second clips. The generator refuses an existing output directory. It uses the macOS Samantha and Milena voices at 195 words per minute. Each set reuses 20 English and 20 Russian phrases for the single-language controls and the 60 combinations in both orders. The code trims trailing silence, adds the requested gap and pads the end to five seconds. Zero gap means no extra silence was inserted. The recordings include synthetic voices, repeated words and silent padding. This makes them unsuitable for estimating spontaneous speech quality.

The following macOS shell commands reproduce one pass. Use three separate passes for the ranges above. All 30 original five-second benchmark processes and 18 GigaAM processes completed with outbound IP access denied. The sandbox profile terminates the benchmark on an outbound IP attempt. The test Mac killed an outbound loopback control with status 137 and let a process with no network calls finish. This test covers the benchmark process. It cannot rule out traffic from separate system services. No privacy settings were changed for these measurements.

```sh
profile='(version 1) (allow default) (deny network-outbound (remote ip "*:*") (with send-signal SIGKILL))'
run_offline_benchmark() {
    /usr/bin/time -l /usr/bin/sandbox-exec -p "$profile" "$bench" "$@"
}
run_offline_benchmark evaluate gigaam "$root/paused/manifest.json"
run_offline_benchmark probe gigaam "$root/paused/manifest.json" en
run_offline_benchmark probe gigaam "$root/paused/manifest.json" ru
run_offline_benchmark evaluate gigaam "$root/connected/manifest.json"
run_offline_benchmark evaluate gigaam "$root/filled/manifest.json"
run_offline_benchmark pipeline gigaam automatic "$root/filled/manifest.json"
for engine in qwen17 qwen06 parakeet whisper appleEnglish
do
    run_offline_benchmark phrases "$engine" "$root/paused/manifest.json"
done
run_offline_benchmark phrases qwen17 "$root/connected/manifest.json"
run_offline_benchmark phrases qwen17 "$root/filled/manifest.json"
run_offline_benchmark pipeline qwen17 automatic "$root/filled/manifest.json"
run_offline_benchmark cleanup apple "$root/paused/manifest.json"
run_offline_benchmark cleanup qwen "$root/paused/manifest.json"
"$bench" feedback
```

For the noise comparison, use the same `root` and `run_offline_benchmark` function. Generate the copies once. Repeat the loop for each pass.

```sh
run_offline_benchmark noise "$root/paused/manifest.json" "$root/noisy"
for folder in "$root/paused" "$root/noisy/filtered" "$root/noisy/hum"
do
    run_offline_benchmark evaluate gigaam "$folder/manifest.json"
    run_offline_benchmark probe gigaam "$folder/manifest.json" en
    run_offline_benchmark probe gigaam "$folder/manifest.json" ru
    run_offline_benchmark evaluate gigaam-dev "$folder/manifest.json"
    run_offline_benchmark evaluate gigaam-dev-10k "$folder/manifest.json"
    for engine in qwen17 qwen06 parakeet whisper
    do
        run_offline_benchmark phrases "$engine" "$folder/manifest.json"
    done
done
```

To measure delivery, unlock the Mac and leave the covered test window open. You can keep keyboard focus in Terminal and press Control-C there to stop. The benchmark uses a private pasteboard and sends no keystrokes. Repeat the loop for each pass.

```sh
for engine in qwen17 gigaam gigaam-dev gigaam-dev-10k qwen06 parakeet whisper
do
    run_offline_benchmark delivery "$engine" "$root/paused/manifest.json"
done
```

For personal evaluation, keep the files in a new local directory and follow the [manifest schema](../Sources/DictationKit/STATE.md). Run `"$bench" evaluate gigaam /path/to/manifest.json` for Multilingual. Use `probe gigaam` with the same manifest and a final `en` or `ru` for the two hints. The three GigaAM settings share the long-recording policy. For MLX models, use `phrases` for the app’s automatic pause handling or `evaluate` to disable it and the Qwen bilingual prefix. The measurement commands print aggregate JSON. The single-file `transcribe` command prints the actual words. Avoid saving its output when working with private recordings.

### Public recordings and attribution

The project does not redistribute recordings or reference text. The evaluation used local copies for noncommercial testing only. The four sets have 477 distinct names and 477 distinct audio file hashes. Recordings were kept intact. The decoder receives 16 kHz mono samples. All files in a manifest were ordered by the SHA-256 digest of their filename, with hashes evaluated as lowercase hexadecimal strings.

1. For English and Russian, use the `en_us` and `ru_ru` test audio and TSV metadata from [Google FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Use the third TSV column for references. Keep numeric WAV filenames and sort each language by the hash of the filename. Take the first 20 per language with 64,000 to 96,000 samples for the primary comparison. From the remaining files with fewer than 480,000 samples, take the first 50 per language for the additional monolingual check.
2. For code switching, use the read test partition from [Yan et al., CS-FLEURS](https://huggingface.co/datasets/byan/cs-fleurs/tree/0cdbf166c5517ae4b6eb1c54248522eedec53017) and the test Parquet from [YapayNet, CS-FLEURS Tagged](https://huggingface.co/datasets/YapayNet/cs-fleurs-tagged/tree/ef88039305ca0b78ab1ccebc7425d2bb025c98fa). Both carry [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Join the tagged `rus-eng` entries to `read/test/metadata.jsonl` by ID and check duration. The 337 recordings are human readings of constructed bilingual prompts by one reader. See the [CS-FLEURS paper](https://www.isca-archive.org/interspeech_2025/yan25c_interspeech.pdf) for the collection method.
3. Sort these 337 entries by the SHA-256 digest of the ID without the extension. Take the first 60 for the primary comparison, the next 100 for a second comparison and the last 177 for the final check. Write the audio bytes to `ID.wav`. Use `text_plain` as the reference. For each clip normalize the `embedded_words` entries using the same letter and number tokenization as the scorer and remove duplicates. This yields 363, 649 and 1,081 marked terms respectively.
