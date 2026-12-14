# Talk Dirty to Me

Local English and Russian dictation for Apple silicon Macs running macOS 15 or later. Start and finish with **⌥ Space**. **Esc** discards the current recording or pending recognition. The waveform in the menu bar opens settings and controls.

Click the Dock icon or switch with **⌘Tab** to return to the last page. **⌘W** closes the window and keeps dictation available. **⌘,** opens Dictation settings. **⌘Q** quits.

[Application plan](docs/APP-PLAN.md) · [Measured results](docs/BENCHMARKS.md) · [Hex and model comparisons](docs/HEX-REVIEW.md) · [Manual checks](docs/VALIDATION.md) · [Architecture decisions](docs/ARCHITECTURE.md)

## Use the local app

1. Open `dist/Talk Dirty to Me.app` on the build Mac. The ZIP contains the same locally signed app. Keep the app at a stable path for macOS permissions. It requires Apple silicon. The ZIP excludes the models.
2. In **Welcome**, switch between English, Russian and Both to see sample text. Click **Get Started**. The examples use no microphone.
3. In **Speech**, choose **Select GigaAM** for mixed English and Russian. If you use an external drive, connect it and choose **Check Drive…**. Look for **Ready** or choose **Download 827.5 MB**. If macOS blocks access, use **Choose Folder…** to select the folder containing the model directories. Changing folders leaves existing downloads in place.
4. In **Access**, choose **Allow Microphone…** when ready. To type directly in other apps, choose **Set Up Accessibility…** and enable Talk Dirty to Me under System Settings → Privacy & Security → Accessibility. Reopen the app if macOS asks. You can practice or use manual copy without Accessibility.
5. In **Controls**, try the shortcut. The keycaps respond without recording. Switch styles to compare the same words. In **Practice**, choose **Record** or use your shortcut. The result stays in the guide. Leaving the step or switching apps clears it.
6. Click **Finish**. Put the caret in a blank TextEdit document and press **⌥ Space**. Wait for the recording meter, say “Проверь pull request завтра” and press **⌥ Space** again. If you chose a different shortcut or hold mode, use those controls. Check mixed-language terms before using the result.

You can jump to any step. **Return** advances and **⌘←** goes back. **Skip Setup** and **Finish** save completion even if you postponed a permission or download. Closing the window keeps your choices and leaves an unfinished guide available on the next launch. Reopen **Setup Guide…** from the waveform menu or **Overview** at any time.

The [local comparison instructions](docs/LIVE-TRIAL.md) cover the optional research app, paired insertion worksheet and offline results viewer on the evaluation Mac. The dictation ZIP contains only the main app.

Choose a different shortcut, hold to talk, an input device, feedback sounds or launch at login in **Dictation**. Recordings finish at 60 seconds. A short tap or steady noise can trigger “No speech detected.” To quit, choose **Quit Talk Dirty to Me** from the waveform menu.

## Models and styles

**We recommend GigaAM Multilingual v2 for mixing English and Russian.** Choose **Select GigaAM** in **AI Models** or the guide’s **Speech** step. **Storage** lists the download first. If it is already installed, selecting it loads the local copy. Choosing a model keeps your text editor and permission choices intact.

Start with **Multilingual** for the [21 supported languages](https://huggingface.co/ai-sage/GigaAM-Multilingual-v2). Try the **English** hint for technical terms in Russian sentences. On [337 mixed readings](docs/BENCHMARKS.md#multilingual-recommendation), GigaAM kept 85.7% of marked English terms without a hint and 90.0% with English. English conditioning increased errors on Russian-only speech. The mixed recordings have one reader. Check your own phrases in **Practice**.

Qwen3-ASR 1.7B remains the default. With **Detect language after pauses** on, it keeps ordinary pauses inside a sentence and uses a [bilingual hint](docs/adr/0027-speech-context.md) when the whole recording stays together. Turn this option off for continuous decoding without the hint. GigaAM has its own language hints. Switching back to Qwen restores the pause preference.

| Local download | Role | Approximate size |
| --- | --- | ---: |
| [GigaAM Multilingual v2](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01) | Recommended for mixed English and Russian | 827.5 MB |
| [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-4bit) | Default speech | 1.61 GB |
| [Qwen3-ASR 0.6B](https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-4bit) | Smaller speech model | 0.71 GB |
| [Parakeet TDT v3](https://huggingface.co/fiorelorenzo/parakeet-tdt-0.6b-v3-mlx-bf16) | Fast speech recognition | 1.25 GB |
| [Whisper Large v3 Turbo](https://huggingface.co/mlx-community/whisper-large-v3-turbo) | Multilingual speech with the [OpenAI tokenizer](https://huggingface.co/openai/whisper-large-v3-turbo) | 1.62 GB |
| [Qwen3 1.7B](https://huggingface.co/mlx-community/Qwen3-1.7B-4bit) | Local text cleanup | 0.98 GB |

[Apple Speech](https://developer.apple.com/documentation/speech/speechanalyzer) and [Apple Intelligence](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) require macOS 26 or later. The app checks speech assets and language model availability separately. macOS manages their installation. Select an available locale for Apple Speech.

- **Verbatim** returns the words and punctuation from the recognizer. A recognizer can omit fillers.
- **Natural** normalizes spacing, initial capitalization and final punctuation. This is the default.
- **Clean** asks an eligible local model to approve bounded deletions of fillers, repetitions or interrupted words. Automatic prefers Apple for supported text and can fall back to Qwen. Turn fallback off to exclude Qwen. An unavailable editor leaves the original transcript intact and displays a notice. Choosing **None** sends the original transcript through directly.

Storage lists the active revisions. Removing an open model moves that revision to Trash. The optional `model-tool` can inspect the same folder and verify every file against the [pinned catalog](Sources/DictationKit/Models.json).

```sh
swift run model-tool list
swift run model-tool install gigaam
swift run model-tool verify gigaam
```

## Privacy and delivery

The app captures audio in memory and has no transcript history, account, telemetry or cloud transcription path. Initial open model downloads contact Hugging Face. Explicit Apple asset installation uses system services. The project stores [preferences and a model path](Sources/DictationKit/STATE.md). The models live outside the bundle.

Direct insertion uses the selected text in the original Accessibility field. When that field requires paste, **Privacy → Allow temporary paste** permits a local clipboard transfer. A new copy wins over restoration. Clipboard managers may observe temporary paste content. Turn the option off to prevent temporary paste.

Known secure input blocks dictation. Missing access, an unknown caret, a changed destination or an unsafe clipboard can produce a manual **Copy** option. The pending result stays in memory until copied, discarded, replaced by another dictation or cleared on quit. A manual copy replaces the clipboard. Check the destination before copying after an uncertain insertion. The app will not repeat a paste it cannot confirm.

## Build from source

Use an Apple silicon Mac with [Xcode](https://developer.apple.com/xcode/), the macOS 27 SDK and command line tools. The microphone code uses the SDK’s new audio tap on macOS 27 and the earlier tap on macOS 15 and 26. The reference build used Xcode 27.2, Swift 6.4.2, the [Metal Toolchain](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components), [XcodeGen 2.46.0](https://github.com/yonaskolb/XcodeGen/releases/tag/2.46.0) and the system GNU Make 3.81. Select full Xcode and install its additional components before building. If the Metal compiler is missing, run `xcodebuild -downloadComponent MetalToolchain`. Initial Swift package resolution needs internet access.

The native build also uses [uvx](https://docs.astral.sh/uv/guides/tools/) and an existing Python interpreter. The reference build used uv 0.13.5 and Python 3.13. Make runs CMake 3.31.6 from a project-local cache with Python downloads disabled. The [native build manifest](Native/GigaAMRuntime/CMakeLists.txt) verifies the transcribe.cpp 0.6.0 archive before compiling its static Metal libraries. This first build needs internet access. The installed app needs no build tools.

Run `make run` from the project root. Stop the local app with `make stop`. Use `make reset` for a clean Xcode build, then `make run` to relaunch. Reset preserves model files, settings, permissions and packaged copies.

| Command | Result |
| --- | --- |
| `make runtime` | Build the pinned GigaAM decoder under `.build/GigaAMRuntime` |
| `make generate` | Prepare the decoder, regenerate the Xcode project and restore the pinned package graph |
| `make build` | Compile and verify the Release app under `.build/Xcode/Build/Products/Release` |
| `make bench` | Build `DictationBench` beside the Release app |
| `make test` | Run Swift package tests and native integration tests |
| `make lint` | Check Swift formatting and [SwiftLint 0.65.1](https://github.com/realm/SwiftLint/releases/tag/0.65.1) |
| `make package` | Create `dist/Talk Dirty to Me.zip`, extract it and verify the app |
| `make check-package` | Verify the local app signature and compare its entitlements with the source file |
| `make verify` | Run both linters, both test suites, the benchmark build and packaging |

The bundle uses local ad hoc signing and the hardened runtime. Rebuilding can trigger another privacy prompt. Public distribution requires separate signing and notarization.

## Development

Run `beans prime` and check `beans list --json` before changing code. Keep the active bean’s checklist current. Record durable design decisions in numbered documents under [docs/adr](docs/adr). Supersede decisions explicitly. Edit `project.yml` and `Dependencies.resolved` to update the native build.

Use Axiom for Apple development when installed. Set `AXBUILD` to the path of its build helper for structured diagnostics. With the helper enabled, Make checks for ongoing Xcode builds before running a new build or test. Normal builds use Xcode and Swift directly.

The platform-bound checks for microphone capture, global shortcuts, cross-app Accessibility and paste, system consent, launch at login, removable drives and system model transitions are described in [manual validation](docs/VALIDATION.md). The test suites exercise their deterministic rules with isolated state. Run the live checks on a consenting Mac before treating a build as verified for daily use.
