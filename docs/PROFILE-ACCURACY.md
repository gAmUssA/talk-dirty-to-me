# Which settings help bilingual dictation?

For “Проверь pull request перед релизом”, try **GigaAM Multilingual v2** with the **English** hint and **Natural**. Save it as a profile for the apps where you dictate technical English inside Russian. For mostly Russian speech or a Russian word inside an English sentence, start with **Multilingual**. Choose **Verbatim** if you want to skip saved spellings.

In **Setup Guide → Practice**, try the same sentence twice. Save a preferred spelling first. Only add an alias if the same error recurs. The alias `редис` for Redis also changes the vegetable in a shopping list. Vocabulary applies across apps, including those with an assigned profile. [How the spelling list works](VOCABULARY.md)

## Where the English hint helps

We replayed the [public recordings](BENCHMARKS.md#public-recordings-and-attribution) on 29 December 2026 on an Apple M5 Max running macOS 27.0.1. The 337 mixed readings come from **one speaker**. [CS-FLEURS](https://huggingface.co/datasets/byan/cs-fleurs/tree/0cdbf166c5517ae4b6eb1c54248522eedec53017) supplies the recording metadata. [YapayNet](https://huggingface.co/datasets/YapayNet/cs-fleurs-tagged/tree/ef88039305ca0b78ab1ccebc7425d2bb025c98fa) supplies the audio and marked English words. The references mark ordinary words as well as names. The original experiment and this replay use the same mixed clips.

| Model and hint | English words retained / 2,093 | Mixed word edits / 6,726 | Latin words retained in Russian readings / 441 | Russian control edits / 1,258 |
| --- | ---: | ---: | ---: | ---: |
| Multilingual v2, English | 1,883 | 605 | 362 | 53 |
| Multilingual v2, Multilingual | 1,794 | 662 | 257 | 44 |
| GigaAM-Dev | 1,740 | 751 | 292 | 49 |
| GigaAM-Dev 10K (Experimental) | 1,674 | 856 | 244 | 47 |

The English hint retained 99 words the unhinted pass missed and lost 10 the unhinted pass got right. That gives **90.0%** retention. The 95% target needs 1,989 words. Even with the answers in hand, choosing the best whole transcript for each clip from all four rows plus the Russian hint would retain 1,913. Counting a word if it appeared in *any* of those five transcripts gives 1,927. Neither calculation is a deployable recognizer. The app runs one model per request.

The last two columns use [Google FLEURS](https://huggingface.co/datasets/google/fleurs/tree/70bb2e84b976b7e960aa89f1c648e09c59f894dd). We counted distinct Latin words in 196 Russian train and development readings, then counted word edits in a separate 70-clip Russian test sample. This control sample differs from the earlier 1,092-word test.

### Does the hint help different readers?

The [FLEURS dataset card](https://huggingface.co/datasets/google/fleurs#dataset-description) says speakers in the training split are separate from the development and test speakers. We used both splits for evaluation only. The English hint improved retention in both groups, with a small increase in word edits. These files do not give a reliable count of individual speakers.

| Russian readings | Latin words with English hint | Without hint | Word edits with hint | Without hint |
| --- | ---: | ---: | ---: | ---: |
| Train, 175 clips | 337 / 409 | 240 / 409 | 332 / 3,893 | 312 / 3,893 |
| Development, 21 clips | 25 / 32 | 17 / 32 | 37 / 334 | 36 / 334 |

We also compared two readings of the same sentence for 35 prompts among those files. We grouped identical references and took the first recording per distinct gender label in the supplied metadata, ordered by filename hash. All 70 audio hashes differed. Of 82 marked words, the English hint kept 62 in both readings, 12 in just one and missed eight in both. Without a hint, the corresponding counts were 41, 18 and 23. These pairs overlap the table above.

## What an explicit spelling can fix

We made 384 short prompts by placing each of 32 names into two Russian sentences with six synthesized English voices. The table counts **exact spelling**, including capitalization, on the last three voices only. Each column starts from the same recognition output. The last column counts newly introduced software names on 24 separate Russian control sentences when using the fixed list of aliases.

| Model and hint | Original / 192 | Preferred names only | Names and fixed aliases | Names and recurring corrections | Unwanted names on controls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Multilingual v2, English | 103 | 133 | 143 | 143 | 3 |
| Multilingual v2, Multilingual | 60 | 81 | 95 | 96 | 13 |
| GigaAM-Dev | 100 | 111 | 133 | 114 | 12 |
| GigaAM-Dev 10K (Experimental) | 107 | 112 | 122 | 118 | 12 |

In the recurring corrections experiment we simulated a person correcting the same name in Practice. We kept one alias per name when at least two of the first three voices made the same mistake. This produced five candidates for Multilingual v2 with the English hint, including “cloud code” for Claude Code. The recurring lists added no unwanted names on these controls. “Cloud code” can still mean something else. The app only saves spellings the user enters and approves. It never watches edits in other apps.

Neither the fixed technical list nor the recurring lists changed the public readings. We also tried three corrections from the first 160 mixed readings with the English hint. Internet for интернет, method for метод and micro expressions for microexpressions changed none of the remaining 177. They retained 967 of 1,081 words before and after. The synthetic spelling gains do not establish a gain on human speech.

In the opposite direction, we inserted a Russian word into an English sentence. Multilingual v2 without a hint kept 128 of 144 words. The English hint kept 100, Dev kept 80 and 10K kept 91. The Russian voice stayed the same. Reusing fragments makes these examples correlated. The next useful check is spontaneous speech from consenting bilingual speakers in both directions.

## How we measured

1. Use the [pinned model revisions](../Sources/DictationKit/Models.json), [public corpus procedure](BENCHMARKS.md#public-recordings-and-attribution) and [local recognizer](../Sources/Engines/GigaAMRecognizer.swift). Run with outbound IP connections blocked, the app’s pause handling and Natural formatting. The Release CLI command `DictationBench probe gigaam /path/to/mixed.json en` independently reproduced the 1,883 retained words and 605 edits.
2. For the extra Russian files, keep positive durations under 480,000 samples. Use the third TSV column. Mark unique Latin words of two or more letters in each Cyrillic sentence, excluding uppercase Roman numerals. For the control, sort the eligible test files by the SHA-256 of the filename including the extension and take 70. Score with [Score](../Sources/DictationKit/Evaluation.swift). Word retention ignores case and punctuation. Count a marked phrase once per clip.
3. For the generated prompts, use Milena for “Проверь … перед релизом” and “Открой документацию для …”. Use Samantha, Karen and Rishi for calibration and Daniel, Moira and Tessa for the second group. Join trimmed 16 kHz mono speech fragments with 40 ms gaps. Reverse the languages for “Find the word … on this page” and “Search the report for …” with 12 Russian words. Include homonyms and everyday sentences in the controls. These are generated examples, with no live microphone input.
4. Use the [24 published spelling pairs](VOCABULARY.md#what-changed-in-the-benchmark) and the eight below. Freeze them before scoring. Compare preferred names, names with fixed aliases and names with recurring corrections separately. For the last list, require an exact surrounding sentence, at least five letters or digits in the variant and a single possible target. Pick the most frequent qualifying variant per name, breaking ties alphabetically. Apply the [production vocabulary pass](../Sources/DictationKit/Vocabulary.swift) to the same transcript each time and check that Verbatim stays unchanged.

| Write as | Also match | Write as | Also match |
| --- | --- | --- | --- |
| Claude Code | клод код | GitHub Actions | гитхаб экшнс |
| vLLM | ви эл эл эм | GigaAM | гига ам |
| VS Code | ви эс код | ChatGPT | чат джи пи ти |
| Grok | грок | Rex | рекс |

For separate Russian readings of developer prompts and podcast mentions, see [the GigaAM-Dev comparison](GIGAAM-DEV.md). We keep the study audio and individual transcripts out of the repository and app.
