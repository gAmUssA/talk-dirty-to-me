# What transfers from ZvuKey

On 2026-12-22 we compared [ZvuKey at 8d17fcd](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/benchmark/dictation/README.md) with the Mac app. The useful ideas were to recheck the destination, measure phrase switches separately from technical terms, and count damage to already correct sentences.

## Editor targeting

ZvuKey's [keyboard edit](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/HEXShared/QuickFix/QuickFixEdit.swift#L97-L119) checks the document, selection and nearby text before Apply or Undo. On macOS, the equivalent safeguard uses the original process, window, Accessibility control and selection. We never read surrounding text. [ADR 0069](adr/0069-editor-readiness.md) records what may settle and what must stop. See [the checks](VALIDATION.md#late-editor-focus).

| Implementation | What informed the Mac change |
| --- | --- |
| [Hex](https://github.com/anomalyco/hex/blob/6c816951f4766b8b64ca67c2c3688c5f24afdd53/src/accessibility/paste_target.rs#L23-L55) | Track window and field identity separately. A window alone cannot identify the intended text box. |
| [Electron](https://www.electronjs.org/docs/latest/tutorial/accessibility) and [EnviousWispr](https://github.com/saurabhav88/EnviousWispr/blob/8d42086aef3ee00a25a1973934ec8169bae363e0/Sources/EnviousWisprServices/AccessibilityWake.swift#L48-L62) | Keep our existing on-demand Electron request. When Chrome exposes no control, ask for the application role. The renderer must still identify an editable field. No background monitoring. |
| [OfflineMask](https://github.com/fongfan999/offlinemask/blob/8ad230dc781051d66f28c9580c52b3c5bbc66801/docs/decisions/0126-chromium-accessibility-tree.md) and [VoiceInk](https://github.com/Beingpax/VoiceInk/blob/8d69152b702dad65cb99ab8c4a6823f94a2ea9a3/VoiceInk/Infrastructure/SystemIntegration/Paste/CursorPaster.swift#L90-L100) | Limit the time spent waiting for focus. Wait only for a known field missing its range. Never repeat a write or a paste. |

## Russian punctuation

**Try an optional review before delivery.** Show the original transcript and proposed punctuation in a nonactivating panel. Offer Apply or Keep Original. Recheck the editor before delivery, preserve explicit spellings and leave Verbatim, identifiers, URLs, numbers and code alone. Test developer spellings separately. Words like “докер” have ordinary meanings too.

We linked the Mac [Natural formatter](../Sources/DictationKit/Transcript.swift) to an isolated test of [ZvuKey’s built-in review](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/HEXShared/QuickFix/RussianDictationReview.swift). The [fixture](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/HEXMobileTests/RussianComparisonTests.swift#L87-L134) lowercases 12 Russian references and removes `.,?!`. It also supplies 199 already correct sentences. No recognition or model download was involved.

| Local text experiment | Exact sentences / 12 | Changes to clean text / 199 |
| --- | ---: | ---: |
| Mac Natural | 3 | 0 |
| Natural followed by the built-in review | 7 | 0 |

The extra pass recovered a greeting question and three sentences with commas. The same counts held in three runs with developer terms enabled and disabled. ZvuKey [reports 10/12 with RUPunct](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/docs/russian-dictation-review.md#what-we-measured) and compares grammar approaches on 384 controls. We did not run those neural packs on the Mac. Some examples informed the rules. Check held-out speech, code and clean Russian before adding a dependency or changing defaults. This experiment ships no review code.

## Speech on the Mac

For switching between complete Russian and English phrases, start with **GigaAM Multilingual v2**. Try its **English** hint for coding. Even the highest-scoring setups kept only 12 of 25 technical terms in Latin script. Use [Vocabulary](VOCABULARY.md) for recurring mistakes. See the separate [human speech results](BENCHMARKS.md#multilingual-recommendation) and [developer prompts](GIGAAM-DEV.md) before choosing a profile.

We generated 96 clips across two sets on the same Mac. Each set has 12 Russian, 12 English, 12 Russian technical and 12 phrase-switch clips. The second set reuses the 24 ordinary references with different speech settings. A splice changes **both speaker and language**. These results cannot predict how one bilingual speaker will sound.

All columns except the last count word insertions, deletions and substitutions. Lower is better. The last counts case-insensitive whole-word matches in the technical sentences. Higher is better.

| Recognizer and setting | Russian / 128 | English / 156 | Technical / 112 | Switches A / 90 | Switches B / 86 | Total switches / 176 | Latin kept / 25 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| GigaAM Multilingual v2, Multilingual | 2 | 2 | 20 | 5 | 0 | 5 | 8 |
| GigaAM Multilingual v2, English | 2 | 2 | 17 | 0 | 0 | 0 | 12 |
| GigaAM-Dev | 0 | 1 | 22 | 23 | 11 | 34 | 9 |
| GigaAM-Dev 10K (Experimental) | 0 | 3 | 17 | 26 | 6 | 32 | 12 |
| Qwen3-ASR 1.7B | 2 | 1 | 25 | 39 | 42 | 81 | 6 |
| Qwen3-ASR 0.6B | 3 | 0 | 29 | 25 | 16 | 41 | 5 |
| Whisper Large v3 Turbo | 1 | 0 | 18 | 3 | 16 | 19 | 12 |
| Parakeet TDT v3 | 2 | 0 | 29 | 25 | 29 | 54 | 1 |

ZvuKey’s simulator also recorded 5 and 0 switch edits for Multilingual v2. Its Dev results were 22 and 7. The Mac [scorer](../Sources/DictationKit/Evaluation.swift) keeps ё and е distinct and ignores case and punctuation. The simulator folds ё to е. Parakeet TDT v3 on the Mac is a different model from ZvuKey’s Parakeet Ultra.

## Where Vocabulary already helps

If you often get “Test Flight”, open **Settings → Vocabulary**, enter **TestFlight** under **Write as** and **Test Flight** under **Also match**. For Russian dictation, try **тест флайт** if that is how your model renders it. An entry accepts one alias. Use **Test a phrase** to preview the result before saving.

We ran `DictationBench transcribe ENGINE WAV` offline for the 24 technical clips and three GigaAM engines. For each of the 72 transcripts we compared Natural alone with two separate passes on the same text. [Vocabulary](../Sources/DictationKit/Vocabulary.swift) used one alias per spelling where indicated. ZvuKey’s [developer option](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/HEXShared/QuickFix/RussianDictationReview.swift#L86-L113) can match several forms of one name. No spellings were installed.

| Latin terms kept out of 25 | Natural | Natural + Vocabulary | Natural + ZvuKey review |
| --- | ---: | ---: | ---: |
| Multilingual v2, Multilingual | 8 | 10 | 11 |
| Dev | 9 | 10 | 12 |
| Dev 10K | 12 | 13 | 14 |

The Mac test list paired GitHub with гитхаб, Docker with докер, Kubernetes with кубернетес, Xcode with икскод, Swift with свифт, Python with пайтон, TestFlight with тестфлайт, Jira with джира and iPhone with айфон. Slack, Zoom, iOS, macOS and API used spelling alone.

Three scoring passes agreed. Neither option changed any of the 199 clean controls. Both changed two of three **additional** dockworker sentences to the software name Docker. This is a reason to preview suggested developer spellings. In a follow-up after seeing the outputs, changing the single TestFlight alias to “Test Flight” brought Multilingual to 11/25. Choosing “тест флайт” brought 10K to 14/25. Those examples show how to tune the existing feature. They are not independent accuracy estimates.

## Reproduce the speech comparison

1. Use [the pinned ZvuKey synthesizer](https://github.com/gAmUssA/ZvuKey/blob/8d17fcdc51d5a7d466b415f2e2a1afd895702554/ios/benchmark/dictation/synthesize.py) from its `ios` directory. Run `uv run --no-project --python 3.12 benchmark/dictation/synthesize.py "$setA"` and repeat with `"$setB" --alternate`. Use empty output directories. The voices are Milena, Samantha and Daniel.
2. In each output directory, separate complete phrase switches from short terms. Run the commands below in Bash with `jq`.
3. Follow [the offline benchmark setup](BENCHMARKS.md#how-to-repeat-the-tests) with installed [pinned models](../Sources/DictationKit/Models.json). For each manifest run `evaluate` with `gigaam`, `gigaam-dev` and `gigaam-dev-10k`, plus `probe gigaam MANIFEST en`. Use `phrases` with `qwen17`, `qwen06`, `whisper` and `parakeet` to match the initial pause setting. GigaAM handles pauses independently.
4. Sum the two sets once per setting. Check `groups.mixed.edits` on switches and `groups.mixed.retained` on technical sentences. We repeated each run three times with outbound IP connections blocked. All group counts repeated exactly with zero fallbacks. Using `evaluate` to turn off pause splitting changed Qwen 1.7B’s switch count from 81 to 90. The other three switch totals stayed the same.

```bash
set -euo pipefail
for group in regular switches; do
  jq --arg group "$group" '{
    version: 1, schema_version: 2, synthetic: true,
    samples: [to_entries[] |
      select((.value.group | contains("-")) == ($group == "switches")) |
      {file: ("u" + ("0" + (.key | tostring))[-2:] + ".wav"),
       language: (if $group == "switches" then "mixed" else .value.group end),
       reference: .value.reference,
       switched: (if .value.group == "ru" or .value.group == "en" then []
                  else [.value.reference | scan("[A-Za-z]+")] end)}]
  }' cases.json > "$group.json"
done
jq -es '(.[0].samples | length) == 36 and (.[1].samples | length) == 12' regular.json switches.json
```
