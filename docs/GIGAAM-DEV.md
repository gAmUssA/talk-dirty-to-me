# GigaAM for Russian developer prompts

**Try GigaAM-Dev for Russian prompts with tool names.** Dev and 10K both wrote “Claude Code” correctly in all nine aligned podcast mentions. Dev kept both “Claude Code” and “GitHub Actions” in 35 of 36 extra voice tests, compared with 18 for 10K. **GigaAM-Dev 10K (Experimental)** recognized more package names in our short prompts. For mixed English and Russian, start with **GigaAM Multilingual v2** and try the English hint. For everyday Russian, leave the hint on Multilingual.

In [0.2.0 or later](../README.md#install-on-your-mac), download either model in **Settings → Storage**. Select it in **AI Models** and try **Practice**. Each download is 255.1 MB. Downloading a model leaves your current selection alone. New installations start with Qwen3-ASR 1.7B.

Save a profile for coding or choose **Use Multilingual v2** to switch back. Before returning to 0.1.3, select an older model and remove any profiles that name a Dev model. You can keep the downloads. [ADR 0067](adr/0067-gigaam-dev-models.md) explains how the app stores these choices.

## What held up

The [community model card](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/blob/102584fc3d286fb9bbfdffdec223141fe8000a2f/README.md) reports a 6.6-fold gain over Hex’s Russian v3 on podcasts. We found a large gain too. The authors did not publish the exact clips, term list or scorer with the weights, so our counts measure an independent sample. Dev scored 127/320 on our short Mac prompts in Hex, well below the reported 270/320. The score rose on Russian-only synthesized voices. On everyday Russian, treating ё and е as equivalent gave 3.69% word error in Hex, close to the reported 3.66%.

We tested on an Apple M5 Max, macOS 27.0.1, on 18 December 2026. The accuracy tables use the Mac app’s local recognizer with Verbatim output and no vocabulary unless otherwise stated. Stock v3 and v4 ran as controls through the same static transcribe.cpp 0.6.0 Metal decoder. They are not app downloads. We ran each set three times and rotated the GigaAM model order between passes. We checked the production path separately, including the app’s [handling of recordings over 25 seconds](adr/0038-gigaam-long-recordings.md). External network access was blocked during recognition.

## Two IT podcasts

| Model | Podlodka / 230 | DevZen / 83 | Total / 313 | Excluding LLM / 211 |
| --- | ---: | ---: | ---: | ---: |
| Stock v3 | 14 | 15 | 29 | 27 |
| Stock v4 | 31 | 35 | 66 | 61 |
| GigaAM-Dev | 103 | 69 | 172 | 111 |
| GigaAM-Dev 10K (Experimental) | 100 | 68 | 168 | 106 |
| Multilingual v2 | 49 | 65 | 114 | 87 |
| v2 with English hint | 113 | 74 | 187 | 147 |
| v2 with Russian hint | 5 | 11 | 16 | 15 |
| Qwen3-ASR 1.7B | 53 | 41 | 94 | 61 |

Dev caught 5.9 times as many exact mentions as v3 and 2.6 times as many as its v4 parent. “LLM” alone accounted for 102 mentions. Removing it reduced the advantage over v3 to 4.1 times. If a single correct spelling earns a name one point, v2 with the English hint covered 44 of 55 names, 10K covered 31 and Dev covered 30. The GigaAM models’ exact hits all aligned within 20 seconds.

Dev got 4 of 7 mentions of GitHub. The v2 English hint got all 7, but only 3 of 9 mentions of Claude Code. The 15-mention lead for the English hint over Dev is uncertain across these conversations. The paired 95% interval for Dev minus v2 with the English hint spans −11.9 to +2.4 percentage points.

We used the [Podlodka 454](https://podlodka.io/454) and [DevZen 549](https://devzen.ru/episode-549/) episode audio and the [Russian IT evaluation glossary and references](https://github.com/vladmesh/ru-it-stt-eval/tree/5954a34e3fa56bfea2d7fe35e387dcf9a3bd3a04). The reference includes machine transcriptions with partial corrections. We used resolved, nonfragment segments from reference seconds 60–3,900 and 0–3,900 respectively. Podlodka’s audio edit differed from the reference. A separate Whisper pass aligned the timelines. Independent timing checks stayed within 1.2 seconds on both episodes.

The 370 clips cover 7,411 seconds. We kept the longest nonoverlapping glossary matches written with Latin letters, yielding 55 distinct entries. We aligned words in order within a 40-second band, counting each mention at most once. A hit required the exact written reference span, including case, spaces and punctuation. Only the reference text and glossary determined which terms counted. The separate Whisper pass supplied timing. With just two episodes and imperfect references, these are approximate mention counts.

## Short prompts

| Model | Russian voice / 160 | English insert / 160 | All / 320 | Ignore case / 320 | Packages / 64 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stock v3 | 6 | 7 | 13 | 22 | 1 |
| Stock v4 | 15 | 21 | 36 | 38 | 1 |
| GigaAM-Dev | 71 | 54 | 125 | 140 | 10 |
| GigaAM-Dev 10K (Experimental) | 89 | 53 | 142 | 170 | 19 |
| Multilingual v2 | 38 | 28 | 66 | 81 | 0 |
| v2 with English hint | 78 | 72 | 150 | 204 | 7 |
| v2 with Russian hint | 7 | 0 | 7 | 7 | 0 |
| Qwen3-ASR 1.7B | 26 | 23 | 49 | 63 | 2 |

Each clip targets one [technical spelling](gigaam-dev-terms.tsv). The score counts a complete literal match anywhere in the output, with word boundaries. A correct name can coexist with an error elsewhere. Packages are a subset of the 320 prompts. Both Dev models got FastAPI in three of four readings. Only 10K got LangGraph (3/4) or LlamaIndex (2/4).

The 10K advantage over Dev on Russian readings was 11.3 percentage points with a paired interval from +4.4 to +18.8. Its advantage over the v2 English hint on the same readings was 6.9 points with an interval from −1.9 to +15.6. The test covers 80 terms repeated four ways.

1. Milena read “Как настроить … на моём компьютере?” at 170 words per minute and “Проверь, работает ли …” at 195. We supplied the phonetic Russian column.
2. Samantha and Daniel read the English column at 185. We joined Samantha’s reading between “Покажи пример” and “в новом проекте”, and Daniel’s after “Объясни, что такое”. Milena read those parts at 180. These clips change speakers mid-sentence.
3. We converted each part to mono 16 kHz signed 16-bit PCM. We kept the span between the first and last samples with magnitude above 32 plus 10 ms on each side when available. We padded complete clips by 100 ms before and 200 ms after. We sorted filenames by SHA-256.

### How much the voice matters

We repeated the two Russian prompts for each term with 18 voices from [Silero V5 CIS Base](https://github.com/snakers4/silero-models/tree/e382298387332f2bf461fe6eadfde99104611b0c). The author reports using this synthesizer for training. We chose the first 18 Russian voice IDs in SHA-256 order and marked word stress. We cannot tell which voices or spellings overlap the training set. Scores on synthetic voices may overstate accuracy on human speech.

| Model | Exact / 2,880 | Range per voice / 160 | Packages / 576 | Claude Code + GitHub Actions / 36 | Dockworker clips with Latin letters / 36 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stock v3 | 111 | 3–9 | 8 | 0 | 0 |
| Stock v4 | 1,097 | 39–87 | 154 | 14 | 27 |
| GigaAM-Dev | 1,782 | 84–112 | 198 | 35 | 28 |
| GigaAM-Dev 10K (Experimental) | 1,880 | 95–114 | 275 | 18 | 26 |
| Multilingual v2 | 1,319 | 56–80 | 112 | 1 | 33 |
| v2 with English hint | 1,504 | 77–89 | 151 | 1 | 36 |
| v2 with Russian hint | 452 | 12–35 | 16 | 0 | 3 |

The last two columns use extra sentences. The first of these requires both tool names with exact case and spacing. The second flags a possible false correction, so lower is better. On these voices, 10K rendered “клод код” as Claude Code all 18 times and “клауд код” as Cloud Code all 18 times. Both Dev models left “картошку фри” in Russian in all 36 additional readings. We reproduced “сосед Docker”, including on stock v4.

On a balanced subset of 320 of the 2,880 readings, Dev scored 192, 10K scored 203, v2 with the English hint scored 178 and Qwen scored 73. We took two voices per sentence before decoding, giving each voice 17 or 18 clips. Across all 2,880 readings, 10K fixed 192 of Dev’s misses and lost 94 names that Dev got right. The net advantage was 3.4 percentage points. The paired 95% interval by term was +0.04 to +7.19 points. The mixed-voice Mac test and these Russian readings favor different models.

### A separate test of 100 more names

The first list included only 16 packages and tools. For a follow-up we fixed [100 other spellings and pronunciations](gigaam-dev-names.tsv) before decoding them. Each group has 20 names. They include libraries, frameworks and tools. Each voice read “Добавь в проект …” once per name. A plus sign before a vowel marks stress for Silero. Milena read the same phonetics without stress marks at 180 words per minute. The last five columns split the Silero total by group.

| Model | Milena / 100 | Silero / 1,800 | JVM / 360 | Data / 360 | Apple / 360 | Python / 360 | Web / 360 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Stock v3 | 2 | 51 | 15 | 18 | 12 | 2 | 4 |
| Stock v4 | 5 | 670 | 146 | 162 | 69 | 148 | 145 |
| GigaAM-Dev | 19 | 814 | 174 | 205 | 95 | 158 | 182 |
| GigaAM-Dev 10K (Experimental) | 23 | 925 | 193 | 212 | 155 | 187 | 178 |
| Multilingual v2 | 11 | 710 | 144 | 169 | 134 | 148 | 115 |
| v2 with English hint | 42 | 807 | 155 | 184 | 153 | 175 | 140 |
| v2 with Russian hint | 0 | 95 | 4 | 25 | 14 | 42 | 10 |

On Silero, 10K beat Dev on 35 names, tied on 41 and lost on 24. The difference was 6.2 percentage points in favor of 10K. The paired 95% interval spanned −0.3 to +12.7 points. These handpicked names do not establish a general advantage on other packages or verify the author’s 10,000-term result.

All 18 Silero voices produced an exact match for Kafka Streams with both Dev models. For Debezium, Dev got 12/18, 10K got 14/18 and v2 with the English hint got 18/18. For Ktor, 10K got 15/18 and Dev got none. For SwiftLint, Dev got 18/18 and 10K got none. The 10K transcripts used “Swiftlint” 13 times and “Swift Lint” five times.

### What you can try in Practice

In two extra Milena readings of “Проверь Claude Code и GitHub Actions”, Dev spelled both names correctly twice. No model reliably distinguished VLM from vLLM in “Запусти VLM через vLLM”. With the English hint, both attempts yielded “VLM через VLM”.

If you see this specific mistake, open **Settings → Vocabulary**. In Natural, set **Write as** to `VLM через vLLM`. For **Also match**, use the spelling you see in your transcript. We chose these aliases after the two Milena examples and then applied them to 36 new readings from 18 Silero voices.

| Model | Also match | Exact phrase before | After |
| --- | --- | ---: | ---: |
| GigaAM-Dev | ВЛМ через VLLM | 7 | 25 |
| GigaAM-Dev 10K (Experimental) | VLM через VLM | 9 | 33 |
| Multilingual v2 | ВЛМ через ВЛМ | 0 | 25 |
| v2 with English hint | VLM через VLM | 0 | 34 |

Each alias left 3,024 unrelated readings and all Verbatim output unchanged. An intentional repetition of VLM would also be replaced. Avoid a rule that changes every standalone VLM.

A separate pass with the [existing 32 spellings](VOCABULARY.md) raised Dev from 125 to 148 exact spellings, 10K from 142 to 158 and v2 with the English hint from 150 to 170. The list also changed ordinary Russian words, including the job title “докер”. The app adds no spellings automatically.

For 10K, try saving **SwiftLint** with **Swift Lint** as an alias, plus **NumPy** and **Testcontainers** with just the desired casing. In Natural this changed the 10K result on those three names from 0 to 42 exact hits out of 54 Silero readings. None of the 1,843 readings of the other 97 names changed. These entries were chosen after seeing the errors and tested on the same output. They are a setup example, excluded from the recognition scores.

## Everyday and mixed speech

| Model | Russian WER | Russian, ё = е | US English WER | Mixed WER | English terms / 2,093 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stock v3 | 5.34% | 4.51% | Russian only | 35.98% | 441 |
| Stock v4 | 4.36% | 3.52% | 5.78% | 10.53% | 1,787 |
| GigaAM-Dev | 4.53% | 3.70% | 6.54% | 11.17% | 1,740 |
| GigaAM-Dev 10K (Experimental) | 4.50% | 3.68% | 11.34% | 12.73% | 1,674 |
| Multilingual v2 | 3.88% | 3.05% | 5.22% | 9.84% | 1,794 |
| v2 with English hint | 5.17% | 4.29% | 5.22% | 8.99% | 1,883 |
| v2 with Russian hint | 4.05% | 3.23% | 5.26% | 16.06% | 1,412 |
| Qwen3-ASR 1.7B | 7.86% | 6.92% | 4.40% | 30.87% | 1,323 |

The app’s initial selection, Qwen3-ASR 1.7B, made the fewest errors on US English. Multilingual v2 made the fewest on Russian. We used Qwen’s default language and pause settings with Verbatim output. It matched the [earlier mixed-speech result](BENCHMARKS.md#multilingual-recommendation). We measured Qwen on the podcasts, Mac prompts and controls, balanced Silero subset, mixed speech and both full reading tests. All three passes returned identical text in each set. The default pause logic split 212 Russian recordings and 72 English recordings.

Lower word error rate (WER) is better. The [full Google FLEURS tests](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd) have 775 Russian recordings (15,098 words) and 647 US English recordings (14,573 words). The 337 [CS-FLEURS readings and marked terms](BENCHMARKS.md#public-recordings-and-attribution) contain 6,726 words from one Russian speaker. We counted substitutions, insertions and deletions over lowercased word tokens, ignoring punctuation. Term retention uses [the app’s normalized word sequence](../Sources/DictationKit/Evaluation.swift). The extra Russian column treats ё and е alike. This comes close to the card’s WER, but its exact scoring policy is unknown.

Dev and 10K made 684 and 680 Russian word edits. The four-edit gap is inconclusive. In the 733 recordings with no Latin letters in the reference, Dev introduced some in 35 clips, 10K in 25, v2 in 5, v2 with the English hint in 166 and Qwen in 19. Some were plausible names or Roman numerals. Neither Dev model added Latin letters on 40 separate Milena controls, including “Мой сосед докер, работает на погрузке” and “Мы заказали картошку фри”.

## Comparing the same files in Hex

We imported the same four files as custom models in the [signed Hex 3.8.1 Apple Silicon client](https://github.com/anomalyco/hex/releases/tag/v3.8.1). We verified the zip’s SHA-256 (`dc6046879d69053b1766a3e4dd67eaa85726104b294eae6ef82be9555740a648`) and all four imported files. The [stock v3 weights](https://huggingface.co/handy-computer/gigaam-v3-e2e-rnnt-gguf/tree/3efd5b39882ceadca5570a8fb9fa1a2c801d6d6d) match the [Hex release’s built-in Russian model](https://github.com/anomalyco/hex/blob/v3.8.1/src/transcription/artifacts.rs#L238-L246). Each clip ran with `hex transcribe FILE --model ID --language ru --json` in a temporary home. This compares recognition on files. It says nothing about microphone capture or inserting text into other apps.

| Hex CLI | Podcasts / 313 | Mac / 320 | Silero / 320 | Russian WER | Russian, ё = е | Mixed WER | Mixed, ё = е | English terms / 2,093 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Stock v3 | 29 | 13 | 11 | 5.34% | 4.51% | 36.04% | 35.46% | 441 |
| Stock v4 | 67 | 36 | 120 | 4.35% | 3.52% | 10.50% | 9.92% | 1,788 |
| GigaAM-Dev | 172 | 127 | 191 | 4.52% | 3.69% | 11.20% | 10.63% | 1,739 |
| GigaAM-Dev 10K (Experimental) | 168 | 142 | 203 | 4.50% | 3.68% | 12.73% | 12.18% | 1,673 |

Both clients counted the same number of Dev and 10K hits on the podcasts. They gave the same Dev transcript on 318 of 320 Mac prompts and 319 of 320 balanced Silero readings. Changing the voice and prompt mix moved the Hex Dev score from 127 to 191. Both fell short of the reported 270. With ё and е treated as equal, the Hex Russian WERs for v3, v4 and Dev were within 0.05 percentage points of the model card.

On mixed speech, counting ё as е gave 10.63% for Dev and 12.18% for 10K. The card reports 10.66% and 12.20%. This small difference is consistent with similar scoring. We kept ё distinct for our main results because the difference can change a word’s meaning.

## How long a short prompt took

Dev took **15.1 ms** at the median with the model already loaded in the app. A fresh Hex CLI call took **211.0 ms**, close to the author’s estimate of 214 ms. The v4 parent and both variants had similar decoder times.

Each cell shows **median / 95th percentile in milliseconds**. We selected every eighth term starting with Claude Code and used all four Mac readings of each, for 40 clips with a median duration of 2.70 seconds. We ran the timing tests separately from the accuracy runs. For each column we took the median of three passes for each statistic, using nearest rank for the 95th percentile.

| Model | Warm decoder | Warm app | Hex CLI |
| --- | ---: | ---: | ---: |
| Stock v3 | 15.0 / 15.8 | n/a | 207.1 / 235.1 |
| Stock v4 | 14.6 / 18.2 | n/a | 211.3 / 241.6 |
| GigaAM-Dev | 14.5 / 15.8 | 15.1 / 16.7 | 211.0 / 234.9 |
| GigaAM-Dev 10K (Experimental) | 14.7 / 16.1 | 15.5 / 17.1 | 215.2 / 241.2 |
| Multilingual v2 | 32.8 / 36.0 | 34.1 / 36.8 | n/a |
| v2 with English hint | 32.7 / 35.7 | 34.3 / 41.5 | n/a |
| v2 with Russian hint | 32.6 / 34.8 | 35.0 / 39.0 | n/a |
| Qwen3-ASR 1.7B | n/a | 118.1 / 174.6 | n/a |

Compare models within a column. Both warm paths start after loading the audio and running one unmeasured utterance. The decoder measures raw recognition. The [app timer](../Sources/Bench/Measure.swift) includes Natural formatting. Each Hex call includes a sandbox launcher, a new process, file access and model loading. These timings exclude microphone capture, AI cleanup and insertion. We didn’t measure the Hex desktop app with a model in memory.

## Model files and verification

The [two pinned files](../Sources/DictationKit/Models.json) match the [published digests and notices](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/tree/102584fc3d286fb9bbfdffdec223141fe8000a2f). Both are 255,076,352 bytes. Compared with the [v4 Q8_0 parent](https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/tree/442d9ac7b0e71f6db48ad8021600a51bf48509c8), the header, tokenizer and 340 of 348 tensor payloads were identical. The eight changed predictor and joint tensors hold 1,580,225 values. The [converter combines a pair of biases](https://github.com/handy-computer/transcribe.cpp/blob/fcdf11ce393741db1bf7a84c9d3b6d74c6684866/scripts/convert-gigaam.py#L85-L88). Counting the additional 1,280 training parameters would explain the reported 1,581,505. The weights cannot verify the training corpus, whether parameters were frozen during training, GPU or elapsed training time.

For uncertainty checks we resampled paired results 10,000 times with seed 20261218. We grouped by target term for short prompts, episode and minute for podcast mentions, reference sentence ID for FLEURS and recording for mixed speech. These percentile intervals describe variation inside the test material. They cannot predict a new speaker’s accuracy.

## Try one clip on all three models

From a source build, [install the three GigaAM downloads](../README.md#models-and-styles) in the same folder and run `make bench`. With the Milena system voice available, run this in Bash from the project root. It synthesizes one short clip and prints the unedited transcripts. It does not need the microphone.

```bash
(
    set -euo pipefail
    bench=".build/Xcode/Build/Products/Release/DictationBench"
    scratch=$(mktemp -d)
    trap 'rm -f "$scratch/prompt.aiff" && rmdir "$scratch"' EXIT
    say -v Milena -r 180 -o "$scratch/prompt.aiff" -- 'Проверь клод код и гитхаб экшенс'
    for model in gigaam-dev gigaam-dev-10k gigaam
    do
        printf '%s  ' "$model"
        "$bench" transcribe "$model" "$scratch/prompt.aiff"
    done
)
```

On this Mac both Dev models spelled both names correctly but dropped the connecting “и” on this untrimmed clip. Multilingual v2 kept the conjunction and wrote “клод код”. The benchmark used the trimming and padding described above. Silence around a phrase can affect the result.

For a [manifest of your own](../Sources/DictationKit/STATE.md), use `DictationBench evaluate gigaam-dev MANIFEST` and `DictationBench evaluate gigaam-dev-10k MANIFEST`. Both support continuous decoding. Only Multilingual v2 supports `probe gigaam MANIFEST en` or `ru`. The [benchmark CLI](BENCHMARKS.md#how-to-repeat-the-tests) reports word errors and normalized term counts. It does not score exact technical spellings.

The local study archive lives under `/Volumes/<drive>/models/Dictation Research/GigaAM-Dev-20261218`. Its `method/README.md` explains how to prepare fresh inputs, rerun the pinned instruments and reproduce the separate scoring. The local `GigaAM-Dev.html` contains the 368 Mac readings and model responses. The archive excludes podcast audio and public speech recordings.
