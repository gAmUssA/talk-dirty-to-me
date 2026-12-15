# Personal vocabulary

Open **Settings → Vocabulary → Try an example**. The preview changes “Проверь кубернетес перед релизом.” to “Проверь Kubernetes перед релизом.” **Cancel** leaves the list empty. **Add Spelling** saves the name and alias on this Mac.

For a name you dictate often, start with its preferred spelling. Add **Also match** only for a recurring alternative. “Git Hub” can become “GitHub” and “кафка” can become “Kafka”. A match has no context, so the person named Kafka will get the same spelling as the software. Use a more specific phrase where this matters.

- In **Setup Guide → Practice**, record a sentence in Natural. **Teach a spelling** lets you enter a preferred spelling and an optional alias. Compare the sentence before and after the change. Only the words you explicitly save enter the list.
- A list holds up to 64 entries. Pause, edit, remove individual entries or clear them all in **Vocabulary**.
- Natural and successful Clean results use the same word list across speech engines. Verbatim, Clean with no editor and cleanup failure preserve the original text. The [rules](adr/0054-personal-vocabulary.md) apply after recognition. The models never receive the list.

## What changed in the benchmark

We tested a list of 24 technical names with an explicit alias for each one and eight extra names. The **same recognized text** went through Natural with and without the list. Each cell counts exact matches **including capitalization**. Each English voice had 144 marked terms. Higher is better.

| Speech settings | Samantha | Karen | Rishi | Total out of 432 | Still missed |
| --- | ---: | ---: | ---: | ---: | ---: |
| GigaAM Multilingual v2, Multilingual | 34 → 78 | 36 → 60 | 29 → 70 | 99 → 208 | 224 |
| GigaAM Multilingual v2, English hint | 63 → 103 | 47 → 75 | 53 → 93 | 163 → 271 | 161 |
| Whisper Large v3 Turbo | 69 → 101 | 50 → 80 | 44 → 76 | 163 → 257 | 175 |
| Qwen3-ASR 1.7B | 38 → 76 | 33 → 73 | 8 → 48 | 79 → 197 | 235 |
| Qwen3-ASR 0.6B | 20 → 68 | 17 → 53 | 22 → 61 | 59 → 182 | 250 |
| Parakeet TDT v3 | 24 → 63 | 14 → 45 | 19 → 52 | 57 → 160 | 272 |

For GigaAM in Multilingual mode, 159 of 432 matched before considering case. That rose to 208 with the list. Of the 109 additional exact spellings, 60 were capitalization fixes and 49 were new matches. Whisper scored highest on the Karen examples. The English hint led on the other two voices. For a mix of Russian-only and bilingual speech, [start with Multilingual](BENCHMARKS.md#multilingual-recommendation) and compare your own phrases.

**False insertions.** Each configuration had 144 sound-alike tests and 144 control sentences. The spelling pass left all 288 unchanged. No marked exact match was lost, and no dictionary term absent from the reference appeared for the first time after correction. The check counted case-insensitive whole terms. It cannot rule out a mistaken substitution in another sentence. Earlier [decoder prompts](HEX-MEASUREMENTS.md#vocabulary-and-false-insertions) sometimes echoed unrelated entries.

## Scope and method

On 15 December 2026 we used the production speech engines and transcript formatter on an Apple silicon Mac with outbound IP blocked for each recognition process. The app settings were Natural and the default pause handling. We ran GigaAM with two hints and the other models with automatic language choice. The unmodified audio and the recognized words were shared within each before-and-after comparison. Verbatim was checked against the raw output for each clip.

The inputs were **synthetic**. English names and controls used the macOS voices Samantha, Karen and Rishi. Russian context always used Milena. Each voice set contained 120 clips with no gap and 120 with a 100 ms gap. Each term appeared at the start, middle or end of a Russian phrase. Each set reused the same spoken fragments, so the 720 examples are correlated. The first voice matched the original study's audio hashes. We fixed the aliases before scoring the first run and kept the list for both additional voices. There was no tuning per model.

Three runs of each configuration gave the same counts. The table counts each case once. Across 54 runs the 95th percentile time for the spelling pass ranged from 20 to 36 microseconds. These measurements exclude audio recognition. The controls cover only this list. The numbers do not estimate accuracy on spontaneous conversations, other accents, Apple Speech or a new vocabulary.

<details>
<summary>Names and aliases used in all runs</summary>

| Write as | Also match | Write as | Also match |
| --- | --- | --- | --- |
| Kafka | кафка | Xcode | X code |
| Kubernetes | кубернетес | Homebrew | Home brew |
| GitHub | Git Hub | Terraform | Terra form |
| PostgreSQL | Postgres Q L | Grafana | графана |
| SwiftUI | Swift U I | OpenTelemetry | Open Telemetry |
| JetBrains | Jet Brains | ClickHouse | Click House |
| Docker | докер | IntelliJ | Intelli J |
| Redis | редис | Jira | джира |
| Redpanda | Red Panda | pull request | пул реквест |
| Confluent | конфлюент | feature flag | фича флаг |
| Qwen | Kwen | code review | код ревью |
| Parakeet | паракит | merge conflict | мерж конфликт |

The eight extra names were OpenAI, Cohere, Nemotron, Whisper, NVIDIA, Axiom, PyTorch and Prometheus.

</details>
