# Try your voice on this Mac

For the first test, connect the external model drive and open `dist/Talk Dirty to Me.app`. These are local, ad hoc signed builds. Keep the apps at their current paths. The ZIP contains the main app only. The optional comparison tools are local research artifacts on the evaluation Mac.

## 1. Check the main app

1. In **Speech**, click **Select GigaAM**. If prompted, choose **Check Drive…** and let macOS read the external drive. If it cannot find the models, use **Choose Folder…** and select `/Volumes/<drive>/models/Talk Dirty to Me`. An installed copy shows **Ready**. An empty folder offers **Download 827.5 MB**. After setup the same model is in **Settings → AI Models** and **Storage**.
2. Start with **GigaAM Multilingual v2**, **Multilingual** and **Natural**. In **Access**, enable the microphone when ready. Accessibility is optional for practice.
3. On **Controls**, press **⌥ Space** twice, or hold and release your selected shortcut in hold mode. The keycaps respond without recording.
4. On **Practice**, use the shortcut or click **Record**. Say “Проверь Kafka и обнови pull request перед релизом.” Stop and check the spelling. Return to **Speech**, choose the **English** hint, and retry the same sentence. Compare a Russian-only phrase too. The English hint can introduce Latin spellings there. Practice clears its text when you leave the step or switch windows.
5. Click **Finish**. Use the waveform menu to change settings or reopen the guide. Check a blank TextEdit document before trying any application that sends messages or executes commands. Without Accessibility, use the manual **Copy** option after recording.

## 2. Compare the same audio

Open `dist/Dictation Trial.app`. This separate app needs its own macOS grants for the drive and, only when recording, the microphone. It reads the production models and three extra files from `/Volumes/<drive>/models/Dictation Research/2026-12-14/weights`. It has no global shortcut, automatic insertion or access to the main app’s live session.

1. The trial opens on **Language hint**. Choose **Try sample**. On the first synthetic phrase, the English hint kept “pull request” in the local check. Try **Next phrase** to compare two terms, then **Vocabulary** for the fixed glossary. The simulated voices do not predict your personal results.
2. For the most useful live test, select **All**. Choose the **App model** to compare against. It uses its own Natural, automatic and pause-detection settings. Changing this picker has no effect on the menu bar app.
3. Click **Record** and speak the displayed phrase into the default microphone once. Stay in the trial and click **Stop and compare**. Use the trial buttons for this test. The usual ⌥ Space shortcut still belongs to the main app. **Esc** cancels an active run or clears idle results.
4. Scroll to see all six results. A missed term appears below the corresponding transcript. Check the words around each name too. On [extra Russian readings](HEX-MEASUREMENTS.md#russian-readings-with-latin-words), the English hint preserved more Latin words but made more total errors. **Your own words** accepts free speech without a reference score. Only the displayed read prompts have known answers.
5. Try at least one English-only and one Russian-only phrase as a control. Change the test or the phrase to clear the previous results. No audio or transcript history is saved. If the drive is missing, reconnect it and try again.

| Test | Comparison in addition to the selected app model |
| --- | --- |
| GigaAM | GigaAM v4 and GigaAM Multilingual v2 in automatic mode |
| Language hint | The same Multilingual v2 weights with automatic and English conditioning |
| Vocabulary | GGUF Whisper Turbo with no prompt and with a fixed set of 32 hints. **Show hints** lists them. |
| All | The five distinct experimental configurations on the same clip |

Each row uses one in-memory clip. The trial's **Auto** corresponds to **Multilingual** in the main app. The decoder receives [no explicit language hint](https://github.com/anomalyco/transcribe.cpp/blob/e5570b1e4584eacfb075d245366dc22a940e0f6e/src/arch/gigaam/model.cpp#L123-L129) and reports no detected language. Times cover recognition and basic formatting after loading. Model verification and cold preparation can take several seconds. The trial uses its own GGUF files and earlier decoder. The main app independently verifies and loads Multilingual v2 and supports normal text delivery and Clean mode. GigaAM v4 and the fixed Whisper glossary remain trial options.

## 3. Check insertion with matched phrases

Use **Practice** for GigaAM or try insertion in an empty document. The original paired worksheet compares Qwen 1.7B and Whisper Turbo only. Open `dist/Dictation Check.html` locally. It works without a server and never requests the microphone. Select Qwen 1.7B in the menu bar app and on the sheet. Dictate into the text box and choose **Score and continue**. Use **No text arrived** for a missed insertion. Repeat the same prompts with Whisper Turbo, switching the app and the sheet separately. Restore your preferred model afterward.

Only paired phrases affect the table. A marked term needs consecutive words in the reference alphabet. Case and punctuation are ignored. Scores count word edits against the displayed prompt. A deliberate rephrasing can count as an error. The sheet keeps counts in memory for the current page. **Reset trial** or a reload clears them. Keep any results you want to remember before closing it.

Read the [model investigation](HEX-REVIEW.md) for benchmark limits and [manual checks](VALIDATION.md) for focus, cancellation, secure fields and pasteboard restoration.

## 4. Explore the recorded benchmarks

Open `dist/Model Results.html` locally. Start with **Mixed speech** and change **Rank by** to compare exact spelling, alphabet, word error rate and warm decoding time. Leave **App models only** off to see GigaAM. That filter preserves the four MLX models from the original study. The [current app comparison](BENCHMARKS.md#multilingual-recommendation) includes the three GigaAM language choices. Expand a row with a click or Return for the underlying counts. **Latin names**, **English** and **Russian** use different recordings.

These are [previous measurements](HEX-MEASUREMENTS.md). This page works offline, reads no microphone or personal results and cannot change the app.
