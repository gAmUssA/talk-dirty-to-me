# [![Talk Dirty to Me · English and Russian dictation for Mac](site/readme.svg)](https://gamov.io/talk-dirty-to-me/)

**Talk Dirty to Me** puts speech at your cursor on the Mac. Mix English and Russian in one sentence or dictate in Ukrainian. Press <kbd>⌥ Space</kbd> and wait for the recording meter. Say “Проверь pull request и пришли мне ссылку,” then press the shortcut again. Transcription runs on your Mac. Insert the text into the focused editor or choose **Copy**.

[Try the interactive example](https://gamov.io/talk-dirty-to-me/) · [Download for Mac](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/TalkDirtyToMe-0.5.0-arm64.dmg) · [Compare with Hex](#how-it-compares-with-hex) · [See the benchmarks](docs/BENCHMARKS.md)

## What’s new in 0.5.0

- **[Try Ukrainian](https://gamov.io/talk-dirty-to-me/#whats-new).** TinyASR handles English, Russian or Ukrainian in a 39.2 MB download. It uses one language per recording. For mixed English and Russian, choose GigaAM Multilingual v2.
- **[Follow the keyboard](#follow-your-keyboard).** With TinyASR or Whisper, start with your active layout or click **EN**, **RU** or **UK** on the recording bar to change the language for this recording only.
- **[Assign a profile to each app](#a-profile-for-each-app).** Use Verbatim in VS Code and Natural in chat. Each profile remembers a speech model, language and style.
- **[Check the last dictation](#privacy-and-delivery).** Open **Last Dictation Report…** to see what the app tried, how long it took and why it offered Copy. The report leaves out your words and app names.

## Install on your Mac

**Apple silicon · macOS 15 or later.** [Version 0.5.0](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.5.0) is signed with Developer ID and notarized by Apple.

**Switching from the preview?** Quit Talk Dirty to Me. If you used Homebrew, run `brew update`, then `brew uninstall --cask talk-dirty-to-me-preview`. If you installed from a DMG, replace the app in Applications.

The stable app uses the same model folder and imports valid dictation preferences once. Check Microphone and Accessibility access again on first launch. If you use History, macOS may ask for Keychain access to open saved phrases.

Open the [DMG](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/TalkDirtyToMe-0.5.0-arm64.dmg), drag Talk Dirty to Me into Applications and eject the disk image. Open the app from Applications.

To install with [Homebrew](https://github.com/gAmUssA/homebrew-talk-dirty-to-me), run

```sh
brew install --cask gamussa/talk-dirty-to-me/talk-dirty-to-me
```

**Upgrading from 0.1.0 or 0.1.1?** These versions need one manual update. Quit the app and replace it in Applications using the DMG. For a Homebrew installation, run `brew update && brew upgrade --cask --greedy talk-dirty-to-me` instead.

In 0.1.2 or later, choose **Check for Updates…** from the waveform menu. **Automatically Check for Updates** is off by default. You choose when to install each update. Starting in 0.5.0, **What’s New…** opens the GitHub release notes for your installed version.

<details>
<summary><b>Verify the disk image</b></summary>

With the DMG in Downloads, paste this block into Terminal to compare your file with the [published SHA-256 checksum](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.5.0/TalkDirtyToMe-0.5.0-arm64.dmg.sha256).

```sh
(
  dmg="$HOME/Downloads/TalkDirtyToMe-0.5.0-arm64.dmg"
  sha256=5d5a826905f3d9abee4702e0ff49d0f19aeadfcd148763b96c5dfb78db792b3e
  printf '%s  %s\n' "$sha256" "$dmg" | shasum -a 256 -c -
)
```

Look for **OK** after the filename. If the checksum fails, discard that file and download it again.

</details>

Speech models download separately. Start with **GigaAM Multilingual v2** for mixed speech. The 828 MB model can live on your Mac or an external drive. Choose **Multilingual** first, then try the English hint for technical terms.

## Start dictating

Focus a document and press <kbd>⌥ Space</kbd>. Look for the app name and **Insert** or **Paste**. **Copy only** means you’ll place the text yourself. The app rechecks the destination before writing. A countdown and VoiceOver announcement mark the last ten seconds of a one-minute recording.

| Action | Shortcut or control |
| --- | --- |
| Start or finish | <kbd>⌥ Space</kbd> or the waveform menu |
| Check a field without recording or typing | Waveform menu → **Check Editor** |
| Cancel a recording or recognition | <kbd>Esc</kbd> |
| Recover undelivered text | Waveform menu → **Copy Text** |
| Copy a recent phrase | Enable **Copy Last Dictation** in **Privacy**, then use the menu or choose a shortcut |
| Find a saved phrase | Enable **Settings → History** first. Then choose **History…** from the waveform menu and press <kbd>⌘ F</kbd> |
| Switch model, language and style together | Save a profile in **Settings → Profiles**, then choose it from the waveform menu |
| Return to the last page | <kbd>⌘ Tab</kbd> or the Dock icon |
| Change the shortcut or enable hold to talk | <kbd>⌘ ,</kbd> |
| Close the window and keep dictating | <kbd>⌘ W</kbd> |
| Quit | <kbd>⌘ Q</kbd> |

<details>
<summary><b>Walk through first launch, permissions and practice</b></summary>

1. Open **Talk Dirty to Me** from Applications. If you built the ZIP locally, open `dist/Talk Dirty to Me.app` on the build Mac. Keep the app at a stable path for macOS permissions.
2. In **Welcome**, try the examples without a microphone. Choose **Set up English + Russian with GigaAM** for mixed speech. Pick an English, Russian or Ukrainian example to try **TinyASR**. The Ukrainian example also offers **Whisper**. **Get Started** keeps your current choice.
3. In **Speech**, review the download. If you use an external drive, connect it and choose **Check Drive…**. Look for **Ready** or choose **Download** beside the model size. If macOS blocks access, use **Choose Folder…** to select the folder containing the model directories. Changing folders leaves existing downloads in place.
4. In **Access**, choose **Allow Microphone…** when ready. Choose **Set Up Typing…** for direct insertion. You can practice without typing access. When **Overview** says **Ready to dictate with Copy**, you can dictate and paste each phrase yourself.
5. In **Controls**, try the shortcut. The keycaps respond without recording. Switch styles to compare the same words. In **Practice**, choose **Record** or use your shortcut. The result stays in the guide. Leaving the step or switching apps clears it.
6. Click **Finish**. Put the caret in a blank TextEdit document and press **⌥ Space**. Wait for the recording meter, say “Проверь pull request завтра” and press **⌥ Space** again. If you chose a different shortcut or hold mode, use those controls. Check mixed-language terms before using the result.

You can jump to any step. **Return** advances and **⌘←** goes back. **Skip Setup** and **Finish** save completion even if you postponed a permission or download. Closing the window keeps your choices and leaves an unfinished guide available on the next launch. Reopen **Setup Guide…** from the waveform menu or **Overview** at any time.

The [local comparison instructions](docs/LIVE-TRIAL.md) cover the optional research app, paired insertion worksheet and offline results viewer on the evaluation Mac. The dictation ZIP contains only the main app.

Choose a different shortcut, hold to talk, an input device, feedback sounds or launch at login in **Dictation**. A short tap or steady noise can trigger “No speech detected.” To quit, choose **Quit Talk Dirty to Me** from the waveform menu.

</details>

### Follow your keyboard

In **Settings → AI Models → Compare…**, download **TinyASR** (39.2 MB) or **Whisper Large v3 Turbo** (1.62 GB), then click its name. Both follow English, Russian and Ukrainian keyboards. In the waveform menu, choose **Language → Follow Keyboard Layout**. The menu says **Default Language** when app profiles are on. GigaAM Multilingual v2 and both Qwen speech models follow English and Russian.

1. Switch to the Ukrainian keyboard and start dictation. The keyboard icon marks **UK** on the recording bar. Try “Перевір зміни й надішли мені посилання.”
2. For the next message, keep the Ukrainian keyboard, speak English and click **EN** before finishing. The waveform menu also offers **This Recording**. The choice applies to the full recording, including words you already said.
3. Start again. The app reads the layout once at the start of each recording. A [profile](#a-profile-for-each-app) with a fixed language takes precedence. Missing and unsupported layouts use **Auto**. Your keyboard, model and saved profile stay as you left them.

TinyASR selects one language per recording in **Automatic**. If it confuses Russian and Ukrainian, select the language or follow the keyboard. On [775 Russian recordings](docs/BENCHMARKS.md#tinyasr), choosing Russian reduced word errors from 1,243 to 1,019. The English result stayed the same.

For mixed English and Russian in the same sentence, try GigaAM Multilingual v2. With a text engine selected, Clean uses Natural formatting and your saved spellings for Ukrainian. See the [language comparison](docs/BENCHMARKS.md#keyboard-language-comparison) and [how the app chooses a language](docs/adr/0081-keyboard-language.md).

### A profile for each app

Save **Code** with Verbatim and **Chat** with Natural in **Settings → Profiles**. Choose **Assign App…** beside Code and pick VS Code. Assign Chat to Claude. The next time you dictate in a verified editor, look for the profile name on the recording panel.

Each [assignment](docs/adr/0079-application-profiles.md) applies to one recording at a time. Unassigned apps and Practice use your defaults. If an assigned model is missing, install it or pause app profiles and try again. Choose a saved profile from the waveform menu to use it everywhere. **Resume App Profiles** brings your assignments back. [Compare English and Russian settings](docs/PROFILE-ACCURACY.md).

**Before returning to 0.4.1**, remove all app assignments. Remove or update profiles that use TinyASR, Ukrainian or Follow Keyboard Layout. Select **Automatic** on TinyASR or Whisper to clear any saved language override, even if another model currently hides it. Finally, choose a [model available in 0.4.1](https://github.com/gAmUssA/talk-dirty-to-me/tree/v0.4.1#models-and-styles). You can keep compatible profiles and model files.

### Choose the right microphone channel

Open **Settings → Dictation → Check Input…** and speak for a few seconds. Pick the channel whose meter follows your voice. The app saves that choice for this microphone, even if another channel is louder. The ten-second check keeps only levels. During dictation, **No signal** means the selected channel sent three seconds of digital silence. Check the channel and mute switch.

## Teach it a name

Open **Settings → Vocabulary → Try an example**. The preview shows what happens when you save **Kubernetes** with **кубернетес** under **Also match**.

| Before | After |
| --- | --- |
| Проверь кубернетес перед релизом. | Проверь **Kubernetes** перед релизом. |

[Toggle the spelling in your browser](https://gamov.io/talk-dirty-to-me/#spelling) or record a sentence in **Setup Guide → Practice** with Natural selected. Choose **Teach a spelling** to compare the same sentence before and after. Only entries you save go on the list.

Up to 64 spellings work across all speech models in **Natural** and after successful **Clean** edits. Verbatim and failed cleanup preserve the recognizer’s text. In a [synthetic test with 24 technical names](docs/VOCABULARY.md), GigaAM Multilingual spelled the marked term exactly, including capitalization, in **208 of 432** attempts with the list, up from 99 without it.

## How it compares with Hex

**Keep *pull request* in English while you dictate in Russian.** In **Speech**, choose **GigaAM Multilingual v2** and leave **Language hint** on **Multilingual**. Try a phrase in **Practice**, switch the hint to **English**, then repeat it. Save the two setups under **Settings → Profiles** to compare them from the waveform menu. A profile stores the speech model, language and style. The app checks the model before switching and keeps your current setup if a download is missing.

| Style | One transcript, three results |
| --- | --- |
| Verbatim | ну проверь проверь **pull request 42** перед релизом |
| Natural | Ну, проверь, проверь **pull request 42** перед релизом. |
| Clean | Проверь **pull request 42** перед релизом. |

[Try the three styles](https://gamov.io/talk-dirty-to-me/#hex). In this example, the app proposed cutting “ну” and one “проверь”. The local Qwen editor approved the change. It can only accept or decline the proposed edit, so “pull request 42” comes straight from the transcript.

On [337 mixed sentences read by one speaker](docs/BENCHMARKS.md#multilingual-recommendation), the English hint preserved **89 more English terms** out of 2,093. On a separate sample of 70 Russian recordings, the same hint cost 13 additional word errors. This test compares two settings in Talk Dirty to Me. In a separate study we [ran GigaAM-Dev and 10K in the app and the Hex CLI](docs/GIGAAM-DEV.md). That comparison covers transcription only.

[Hex](https://github.com/anomalyco/hex#readme) inspired this project. Its catalog includes multilingual models and a [Russian-only GigaAM v3](https://github.com/anomalyco/hex/blob/b08040c235424319099f92610b98056dba6d89e4/src/transcription/definitions.rs#L635-L648). Hex also supports custom vocabulary and history. Talk Dirty to Me pairs bilingual GigaAM with local editing and the same saved spellings you use with Whisper or Qwen. Try a phrase in **Practice**, then use **Check Editor** to see whether your Mac can deliver the result.

Choose [how to get a phrase back](#get-a-phrase-back). Keep one in memory for ten minutes, or search up to 100 encrypted phrases on this Mac. Both options start off. See the [Hex review](docs/HEX-REVIEW.md), [model measurements](docs/HEX-MEASUREMENTS.md) and [what to test next](docs/APP-PLAN.md#what-to-test-next).

## Models and styles

**We recommend GigaAM Multilingual v2 for mixing English and Russian.** Use the bilingual setup button on **Welcome**, or choose **Select GigaAM** in **AI Models** or the guide’s **Speech** step. **Storage** lists the download first. If it is already installed, selecting it loads the local copy. Choosing a model keeps your text editor and permission choices intact.

Start with **Multilingual** for the [21 supported languages](https://huggingface.co/ai-sage/GigaAM-Multilingual-v2). In the [mixed-speech benchmark](docs/BENCHMARKS.md#multilingual-recommendation), selecting **English** raised retention of marked English terms from 85.7% to 90.0%. For Russian-only speech, **Multilingual** made fewer errors.

In Setup or **AI Models**, choose **Compare…** to see what each model does. **Download** keeps your current model selected. Click a model’s name to switch.

Click **Pause** in Setup or Storage to finish a download later. Reconnect the same drive and choose **Resume**. If all bytes arrived before an interruption, **Verify** checks the files locally.

**Storage** shows how much space speech models, text cleanup and paused downloads use in the selected folder. To free space, choose **Discard…** on an unfinished download. Installed models stay in place.

**For a small offline install**, choose **TinyASR**. The download includes speech recognition, voice detection and language detection. It had the lowest Ukrainian word error rate in our [three-language test](docs/BENCHMARKS.md#tinyasr). Qwen3-ASR 1.7B scored better for English and GigaAM Multilingual v2 scored better for Russian.

**For Russian coding prompts**, download **GigaAM-Dev** in **Settings → Storage**, then select it in **AI Models**. Try **GigaAM-Dev 10K (Experimental)** for less common package names. Each model is an optional 255.1 MB download. [Compare the GigaAM models](docs/GIGAAM-DEV.md) on the same recordings.

Both models can turn ordinary Russian words into English names. Choose **Use Multilingual v2** in **AI Models** to switch back, or save separate profiles for coding and everyday dictation.

Qwen3-ASR 1.7B remains the default. With **Detect language after pauses** on, it keeps ordinary pauses inside a sentence and uses a [bilingual hint](docs/adr/0027-speech-context.md) when the whole recording stays together. Turn this option off for continuous decoding without the hint. Only Multilingual v2 offers language hints in the GigaAM family. Switching back to Qwen restores the pause preference.

<details>
<summary><b>Compare downloads and run the model verification tool</b></summary>

| Local download | Role | Approximate size |
| --- | --- | ---: |
| [GigaAM Multilingual v2](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01) | Recommended for mixed English and Russian | 827.5 MB |
| [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR/tree/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models) | English, Russian or Ukrainian, one language per recording | 39.2 MB |
| [GigaAM-Dev](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/tree/102584fc3d286fb9bbfdffdec223141fe8000a2f) | Russian developer prompts | 255.1 MB |
| [GigaAM-Dev 10K (Experimental)](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/tree/102584fc3d286fb9bbfdffdec223141fe8000a2f) | Rare package names in Russian prompts | 255.1 MB |
| [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-4bit) | Default speech | 1.61 GB |
| [Qwen3-ASR 0.6B](https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-4bit) | Smaller speech model | 0.71 GB |
| [Parakeet TDT v3](https://huggingface.co/fiorelorenzo/parakeet-tdt-0.6b-v3-mlx-bf16) | Fast speech recognition | 1.25 GB |
| [Whisper Large v3 Turbo](https://huggingface.co/mlx-community/whisper-large-v3-turbo) | [English, Russian and Ukrainian keyboards](#follow-your-keyboard). Multilingual speech with the [OpenAI tokenizer](https://huggingface.co/openai/whisper-large-v3-turbo) | 1.62 GB |
| [Qwen3 1.7B](https://huggingface.co/mlx-community/Qwen3-1.7B-4bit) | Local text cleanup | 0.98 GB |

[Apple Speech](https://developer.apple.com/documentation/speech/speechanalyzer) and [Apple Intelligence](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) require macOS 26 or later. The app checks speech assets and language model availability separately. macOS manages their installation. Select an available locale for Apple Speech.

- **Verbatim** returns the words and punctuation from the recognizer. A recognizer can omit fillers.
- **Natural** normalizes spacing, initial capitalization and final punctuation. This is the default.
- **Clean** asks an eligible local model to approve bounded deletions of fillers, repetitions or interrupted words. Automatic prefers Apple for supported text and can fall back to Qwen. Turn fallback off to exclude Qwen. An unavailable editor leaves the original transcript intact and displays a notice. Choosing **None** sends the original transcript through directly.

Storage lists the active revisions. Removing an open model moves that revision to Trash. The optional `model-tool` can inspect the same folder and verify every file against the [pinned catalog](Sources/DictationKit/Models.json). Replace `gigaam` with `gigaam-dev` or `gigaam-dev-10k` to install and verify a developer model.

```sh
swift run model-tool list
swift run model-tool install gigaam
swift run model-tool verify gigaam
# Optional compact model for English, Russian and Ukrainian
swift run model-tool install tinyasr
swift run model-tool verify tinyasr
```

</details>

## Privacy and delivery

Audio stays in memory. History is off by default. When enabled, it stores encrypted text on this Mac with a separate key in Keychain. There’s no iCloud sync, account, telemetry or cloud transcription. Saved spellings and up to eight named profiles stay in local settings. Initial open model downloads contact Hugging Face. Explicit Apple asset installation uses system services. Update checks contact GitHub. Choosing **What’s New…** opens GitHub in your browser with the app version in the URL. See [what the app stores](Sources/DictationKit/STATE.md).

Put the cursor in a blank document and choose **Check Editor** from the waveform menu. The panel explains how dictation would reach the cursor or why the check failed, without recording or reading document text. If a supported browser shows a caret before macOS can see the field, the check waits briefly and tries once more. After moving the cursor, choose **Check Again**. Starting dictation always checks the field afresh.

If typing access is missing, choose **Privacy…** in the panel or open **Settings → Privacy** in Talk Dirty to Me. Choose **Open Settings…**. Under **Privacy & Security**, enable Talk Dirty to Me. The pane is **Accessibility** on macOS 15 and 26, **Device Control and Data Access** on 27.0 through 27.2 and **System & App Protection Override** on 27.3.

In **Review Report**, **Planned delivery** shows what the app will try when you dictate. The [report](docs/adr/0065-editor-diagnostics.md) leaves out the app name, document, field contents and dictation. **Copy Report** replaces this Mac’s clipboard. Nothing is sent automatically.

**After dictating**, open **Last Dictation Report…** in the waveform menu or **Overview**. The [report](docs/adr/0078-last-dictation-report.md) shows the editor type, model, processing time, what the app tried and what it could confirm. If it offered Copy, check the reason before pasting again. A cursor change is evidence of insertion. The app never reads back the words to check.

Preview the report before choosing **Copy Report**. It contains no dictated text, app names or clipboard contents. **Clear Report**, starting another dictation or quitting removes it from memory. History and Copy Last work independently.

If typing access is on but **Check Again** still reports missing access, save any pending text with **Copy**. Use **Show App in Finder** to locate the running app. In System Settings, remove just the old Talk Dirty to Me entry and add this copy. Reopen it if macOS asks. Choose **Check Again**, return to your editor and run [**Check Editor**](docs/VALIDATION.md#field-and-clipboard-checks) again. Granting permission never replays a pending dictation.

If a new text box is slow to report its cursor, [the app checks again](docs/adr/0069-editor-readiness.md). The shortcut can [wait briefly for a web editor](docs/adr/0076-browser-dictation-readiness.md) in a supported browser or Electron app. Wait for the recording cue before speaking. Stay in the same field until your words appear. If you switch tabs or fields, check the original before choosing **Copy**.

For a search, open **Spotlight** with <kbd>⌘ Space</kbd> and use <kbd>⌥ Space</kbd> to dictate. Keep the search open until the query appears. Closing the panel during recognition sends the result to **Copy**.

For the [ChatGPT Mac message box](docs/adr/0074-chatgpt-composer.md), [Grok Bot chats and the main VS Code editor](docs/adr/0068-grok-vscode-insertion.md), [Claude Desktop chats and web forms in Chrome](docs/adr/0066-web-editor-paste.md), [Brave](docs/adr/0077-brave-web-fields.md) or [Safari](docs/adr/0063-safari-page-insertion.md), turn on **Privacy → Allow temporary paste**. Place the cursor in the field and choose **Check Editor**. Look for **Temporary paste**. With the setting off, choose **Copy** after dictating and paste the text yourself. Browser address bars can still use direct insertion.

If the app can’t confirm a paste, check the destination first. If your words are missing, choose **Copy** and paste once. In VS Code’s integrated terminal, use **Copy** and review the line before pasting.

In **Terminal, iTerm2, Ghostty and Rex**, enable **Privacy → Allow temporary paste**. The app sends a single line to the original pane with Command-V and leaves Return to you. Review the line before pressing Return. Avoid dictating passwords. A shell may hide input without reporting a protected field.

A terminal can redraw the line without telling macOS where the cursor went. If you stay in the same pane, the panel stays closed. If focus moves after the paste, a brief reminder asks you to check the original pane. When the app can’t verify the paste, **Copy Text** stays in the waveform menu. Check whether the words are already there before you paste again.

**Try dictation in Rex.** In a local Rex session, run `rex window new "Dictation test" --shell=none -- /bin/cat`. Choose **Check Editor** from the waveform menu. The test tab echoes your words without executing them. Close it with **Control-C**. Rex Remote Control can stay off.

The app verifies the original editor and its selection before writing. A focused terminal pane or Spotlight field can use temporary paste when it consistently omits the range. It can follow nested focus and asks Electron apps to expose their editor controls when you initiate a check or dictation. When a field requires paste, **Privacy → Allow temporary paste** permits a local clipboard transfer. A new copy wins over restoration. Clipboard managers may observe temporary paste content. Turn the option off to prevent temporary paste.

**Password fields block recording.** If another app keeps [macOS Secure Input](docs/adr/0062-secure-input-and-focused-controls.md) on, you can still dictate into a verified text field. If the app can’t verify the field, finish any password entry, check typing access and try **Check Editor** again.

A read-only field, a missing selection, several cursors, a changed destination or an unsafe clipboard can produce a manual **Copy** option. A manual copy replaces the clipboard. After an edit, the app checks how far the cursor moved. If it cannot confirm the change, inspect the document before copying. The app never repeats an uncertain write.

### Get a phrase back

- **Pending text.** If delivery fails or a paste is uncertain, choose **Copy Text** from the waveform menu. **Check Editor** and a cancelled, blocked or failed attempt leave the previous phrase available. It stays in memory until you copy it, choose **Discard Text**, get a new usable result or quit.
- **Copy Last Dictation.** It’s off by default. Turn it on in **Settings → Privacy** before recording. The app keeps one confirmed or copied phrase in memory for ten minutes. Use the menu or set a shortcut. Pending text takes priority. Copying the recent phrase never types it into an app or extends its lifetime.
- **Clear Last Dictation** removes the recent phrase. Turning recovery off or quitting clears it too. Pending text has its own **Discard Text** action. Clearing either leaves the Mac clipboard alone. Practice stays out of both.

#### Search a few days of dictation

Open **Settings → History**, choose **1 hour**, **1 day** or **7 days**, then click **Turn On History**. The app saves up to 100 phrases after it confirms an insertion or you copy pending text. Only recordings started while saving was on qualify. Practice, discarded text, protected fields and audio stay out.

Choose **History…** from the waveform menu and press <kbd>⌘ F</kbd>. Search for `pull request` to find “Проверь pull request и пришли мне ссылку.” Hover over a timestamp to see when the phrase expires. **Copy** puts the full phrase on the clipboard. You choose where to paste it.

**Pause Saving** keeps existing phrases until they expire. The trash button removes one phrase. **Clear All** includes phrases hidden by your search. **Turn Off** deletes the archive and its key. These actions leave Copy Last, pending text and your clipboard alone. Increasing the time limit applies only to new recordings. Expired entries are removed on the next successful launch if the app was closed.

<details>
<summary><b>Can I go back to an older preview?</b></summary>

Stable and preview settings are separate after the first import. They share the same encrypted History archive. Before downgrading, turn off History in the current app if you want to erase saved phrases. Previews before 8 ignore the archive and cannot expire it.

Previews 5–8 use the same settings. Previews 1–4 can read your preview settings until you enable Copy Last or save a spelling or profile. If an older build offers to reset your settings, quit it and reopen the newer build to keep your data.

To make the settings readable by Previews 1–4, first write down entries you want to keep. In Preview 8, turn off Copy Last, remove all saved spellings and profiles, then quit. Removing the entries deletes them. Pausing the vocabulary leaves its entries saved.

</details>

## Build from source

Use an Apple silicon Mac with [Xcode](https://developer.apple.com/xcode/), the macOS 27 SDK and command line tools. The microphone code uses the SDK’s new audio tap on macOS 27 and the earlier tap on macOS 15 and 26. The reference build used Xcode 27.2, Swift 6.4.2, the [Metal Toolchain](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components), [XcodeGen 2.46.0](https://github.com/yonaskolb/XcodeGen/releases/tag/2.46.0) and the system GNU Make 3.81. Select full Xcode and install its additional components before building. If the Metal compiler is missing, run `xcodebuild -downloadComponent MetalToolchain`. Initial Swift package resolution needs internet access.

The native build also uses [uvx](https://docs.astral.sh/uv/guides/tools/) and an existing Python interpreter. The reference build used uv 0.13.5 and Python 3.13. Make runs CMake 3.31.6 from a project-local cache with Python downloads disabled. The [native build manifest](Native/GigaAMRuntime/CMakeLists.txt) verifies the transcribe.cpp 0.6.0 archive before compiling its static Metal libraries. Install [Rust and Cargo](https://www.rust-lang.org/tools/install) for Apple silicon before the first native build. The [TinyASR build](Native/TinyASRRuntime/CMakeLists.txt) uses Git to fetch pinned source files, verifies them and compiles the decoder offline. We tested Rust 1.100.1. The first build needs internet access for source and tools. Speech models download separately. The installed app needs no build tools.

Run `make run` from the project root. Stop the local app with `make stop`. Use `make reset` for a clean Xcode build, then `make run` to relaunch. Reset preserves model files, settings, permissions and packaged copies.

| Command | Result |
| --- | --- |
| `make runtime` | Build the pinned GigaAM and TinyASR decoders under `.build` |
| `make generate` | Prepare the decoders, regenerate the Xcode project and restore the pinned package graph |
| `make build` | Compile and verify the Release app under `.build/Xcode/Build/Products/Release` |
| `make bench` | Build `DictationBench` beside the Release app |
| `make test` | Run Swift package tests and native integration tests |
| `make lint` | Check Swift formatting and [SwiftLint 0.65.1](https://github.com/realm/SwiftLint/releases/tag/0.65.1) |
| `make package` | Create `dist/Talk Dirty to Me.zip`, extract it and verify the app |
| `make development APPLE_TEAM_ID=A1B2C3D4E5` | Reuse a [local Apple Development identity](docs/RELEASING.md#keep-a-stable-identity-for-local-tests). Replace the example team ID. |
| `make dmg` | Create and verify a [bilingual drag-to-install DMG](docs/RELEASING.md#check-the-installer-in-finder) with a Retina waveform background. Requires Python 3.11+ and uv. |
| `make dmg DISTRIBUTION=stable` | Rehearse the stable bundle ID and embedded Sparkle framework with updates disabled |
| `make archive RELEASE_VERSION=0.1.0 RELEASE_BUILD=9` | Build and verify an ad hoc Apple silicon archive for Xcode Organizer |
| `make notarize` | [Sign and notarize locally](docs/RELEASING.md#notarize-on-this-mac) with a Developer ID Application certificate and Keychain profile |
| `make check-release` | Run the [release rehearsal](docs/RELEASING.md#rehearse-locally) with the pinned tools |
| `make check-package` | Verify the local app signature and compare its entitlements with the source file |
| `make verify` | Run both linters, both test suites, the benchmark build and packaging |

The default local build uses ad hoc signing and the hardened runtime. Rebuilding can trigger another privacy prompt. Public distribution requires separate signing and notarization.

The [stable app](docs/adr/0059-stable-distribution.md) has a separate bundle identifier. macOS may ask for login or Keychain access again. Stable releases since 0.1.2 use a [signed Sparkle feed](docs/RELEASING.md#enable-signed-updates). Local ad hoc builds leave updates off.

## Development

[Product plan](docs/APP-PLAN.md) · [Architecture decisions](docs/ARCHITECTURE.md) · [Release and signing guide](docs/RELEASING.md) · [Manual checks](docs/VALIDATION.md)

The [product site](https://gamov.io/talk-dirty-to-me/) uses plain HTML, CSS and JavaScript. Open `site/index.html` directly to try it. With [Node 22 or later](https://nodejs.org/) and [Chrome](https://www.google.com/chrome/) installed, run `cd Tests/Site && npm ci --ignore-scripts && npm test`. The tests use the lockfile’s Playwright Core and the installed browser. Run `SITE_URL=https://gamov.io/talk-dirty-to-me/ npm test` from the same directory to check the deployed site, its Open Graph image and the public DMG against its SHA-256. This downloads the disk image without installing it.

Run `beans prime` and check `beans list --json` before changing code. Keep the active bean’s checklist current. Record durable design decisions in numbered documents under [docs/adr](docs/adr). Supersede decisions explicitly. Edit `project.yml` and `Dependencies.resolved` to update the native build.

Use Axiom for Apple development when installed. Set `AXBUILD` to the path of its build helper for structured diagnostics. With the helper enabled, Make checks for ongoing Xcode builds before running a new build or test. Normal builds use Xcode and Swift directly.

The platform-bound checks for microphone capture, global shortcuts, cross-app Accessibility and paste (including Spotlight and terminal panes), system consent, login Keychain access, launch at login, removable drives and system model transitions are described in [manual validation](docs/VALIDATION.md). The test suites exercise their deterministic rules with isolated state. Run the live checks on a consenting Mac before treating a build as verified for daily use.
