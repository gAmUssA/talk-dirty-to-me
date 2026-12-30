# Talk Dirty to Me — Native macOS Dictation

## 1. Product vision

Build a native, fast, subscription-free alternative to Wispr Flow for Apple silicon Macs, starting with your M5 Max.

The application supports English–Russian code-switching, configurable transcription styles and interchangeable local AI engines, including Apple Intelligence.

- Fully local speech recognition and text processing.
- Independent selection of voice and text models.
- System-wide dictation.
- No subscriptions, API keys, accounts or telemetry.

## 2. Configurable AI engines

Users can independently choose the speech recognition engine and the text processing engine.

### Speech recognition

| Engine | Purpose |
|---|---|
| **GigaAM Multilingual v2** | Recommended for mixed English and Russian, with an optional language hint |
| [TinyASR](BENCHMARKS.md#tinyasr) | Compact offline model for English, Russian or Ukrainian with automatic detection, keyboard layout or a manual choice |
| [GigaAM-Dev](GIGAAM-DEV.md) | Russian prompts with English developer tools and services |
| [GigaAM-Dev 10K (Experimental)](GIGAAM-DEV.md) | Less common libraries and package names in Russian prompts |
| **Qwen3-ASR 1.7B** | Default speech model |
| Qwen3-ASR 0.6B | Lightweight alternative |
| NVIDIA Parakeet TDT v3 | High-speed recognition |
| Whisper Large v3 Turbo | Multilingual compatibility |
| **Apple Speech** | Native, on-device Apple transcription |

Choose **Set up English + Russian with GigaAM** on Welcome, or **Select GigaAM** in **Speech** or **AI Models**. Start with **Multilingual**. Use **Practice** to compare your own examples with the **English** hint. In [337 mixed sentences](BENCHMARKS.md#multilingual-recommendation) read by one speaker, the English hint preserved 89 more of the 2,093 marked English terms. The hint also increased word errors on Russian-only recordings. The [full comparison](HEX-MEASUREMENTS.md) covers additional models tested outside the main app.

Apple Speech uses [SpeechAnalyzer and SpeechTranscriber](https://developer.apple.com/documentation/speech/speechanalyzer) with system-managed model downloads.

### Text processing

| Engine | Purpose |
|---|---|
| None | Direct transcription |
| **Apple Intelligence** | Native, on-device text cleanup |
| Qwen3 1.7B | Lightweight bilingual cleanup |
| Automatic | Select a compatible installed engine |

Apple Intelligence uses Apple's [Foundation Models framework](https://developer.apple.com/documentation/foundationmodels), specifically the on-device system language model.

**Important limitation:** Apple Intelligence currently supports English but [does not list Russian among its supported languages](https://support.apple.com/en-us/121115). Apple Speech has separate language availability requirements. Check both capabilities independently at runtime.

For mixed English–Russian dictation, default to a multilingual recognition model and use Qwen for cleanup when Apple Intelligence cannot process the transcript.

### Example configurations

| Configuration | Voice engine | Text engine |
|---|---|---|
| Apple Native | Apple Speech | Apple Intelligence |
| Bilingual | GigaAM Multilingual v2 | Qwen3 1.7B |
| Bilingual with pause detection | Qwen3-ASR 1.7B | Qwen3 1.7B |
| Ukrainian keyboard | TinyASR | None |
| Lightweight | Qwen3-ASR 0.6B | None |
| Hybrid | Qwen3-ASR 1.7B | Apple Intelligence |
| Compatibility | Whisper Turbo | Qwen3 1.7B |

Apple integrations are available on macOS 26+ where supported. Earlier supported systems retain the open-model engines.

## 3. User experience

A Mac app reachable from the Dock, Command-Tab and the menu bar. Closing the settings window leaves the shortcut and waveform menu active. A floating recording capsule uses an animated waveform, native Liquid Glass on supported systems, SF Symbols and automatic light/dark mode.

The overlay preserves keyboard focus.

### Dictation controls

| Mode | Behavior |
|---|---|
| Toggle (default) | Press `⌥ Space` to start and finish |
| Push-to-talk | Hold a configurable shortcut while speaking |
| Cancel | Press Escape to discard the active request |
| Recover pending text | Choose **Copy Text** from the waveform menu. Failed and cancelled attempts preserve it. |
| Understand a failed insertion | Open [Last Dictation Report](adr/0078-last-dictation-report.md) to see the attempted method, outcome, reason, model and processing time. |
| Recover a recent result | Enable **Copy Last Dictation** in Privacy and choose the menu or a shortcut. The most recent confirmed or copied phrase expires after ten minutes or when the app quits. |

### Transcription styles

| Style | Example output |
|---|---|
| **Verbatim** | ну проверь проверь pull request 42 перед релизом |
| **Natural** (default) | Ну, проверь, проверь pull request 42 перед релизом. |
| **Clean** | Проверь pull request 42 перед релизом. |

Verbatim preserves the recognizer’s output. Natural applies punctuation, capitalization and spacing. In Clean, the selected local editor can approve specific cuts for fillers, repetitions and interrupted words. [Try these three styles](https://gamov.io/talk-dirty-to-me/#hex). They use the same supplied transcript. Recognition errors can survive every style.

### Profiles and app assignments

Choose the speech model, language and style in **AI Models**, then save a name under **Profiles**. Try **Chat** for GigaAM Multilingual with Natural and **Terminal** for the same model with Verbatim. Choose **Assign App…** on a saved profile to apply it at a verified editor. The recording panel shows the assignment. A missing model stops recording before the microphone opens.

Choosing a saved profile manually pauses assignments. Resume them from the waveform menu. Practice always uses the current manual settings. [ADR 0079](adr/0079-application-profiles.md) covers automatic selection and [ADR 0055](adr/0055-manual-dictation-profiles.md) describes the original manual choices.

### Personal vocabulary

In **Settings → Vocabulary**, enter a preferred spelling such as **Kubernetes**. Add **кубернетес** to **Also match** if that is how the recognizer writes it. **Try an example** lets you preview a change before you save anything. In **Setup Guide → Practice**, choose **Teach a spelling** to try it on the same sentence.

The optional list works across speech engines. It matches whole names after Natural formatting or successful Clean processing. Verbatim and the original-text fallback keep their exact output. The app never reads documents to learn new words. Pause the list or remove entries in Settings. See [names, aliases and measured results](VOCABULARY.md) and [ADR 0054](adr/0054-personal-vocabulary.md).

### Settings

The Models settings screen provides independent selectors and clear availability indicators. Setup and Storage can [pause and resume](adr/0072-resumable-model-downloads.md) open model downloads on the chosen drive. Storage can discard an unfinished download after confirmation.

In Dictation, [Check Input](adr/0071-microphone-channels.md) shows each channel's level on request. Save one choice per microphone. Warn during recording if the chosen channel sends three seconds of digital silence.

```text
AI Models

Speech recognition
  Engine                GigaAM Multilingual v2 ▾
  Language hint         Multilingual          ▾
  Status                ● Ready

Text processing
  Engine                Qwen3 1.7B            ▾
  Style                 Clean                  ▾

Model management
  Apple Speech          System managed
  Apple Intelligence    Available
  GigaAM Multilingual v2 Installed
  TinyASR               Download
  Qwen3-ASR 1.7B        Download
  Qwen3 1.7B            Installed
  Whisper Turbo         Download
```

Additional settings cover shortcuts, launch at login, microphone selection, feedback sounds, privacy and storage.

## 4. Technical architecture

| Component | Technology |
|---|---|
| Target platform | Apple silicon, macOS 15+ |
| Language | Swift 6 |
| Interface | SwiftUI and AppKit |
| Audio capture | AVAudioEngine |
| Open speech models | MLX Audio Swift, the [static GigaAM decoder](adr/0037-static-gigaam-runtime.md) and [TinyASR](adr/0082-tinyasr-distribution.md) |
| Apple speech recognition | SpeechAnalyzer |
| Open text models | MLX Swift LM |
| Apple Intelligence | Foundation Models |
| Acceleration | Metal, MLX and Apple-managed inference |
| Text insertion | Accessibility API and clipboard fallback |
| Persistence | UserDefaults and Application Support |
| Build | Xcode, Swift Package Manager, CMake and Cargo |

```mermaid
flowchart TD
    A[Global shortcut] --> B[Audio capture]
    B --> C{Speech engine}
    C --> D[Apple Speech]
    C --> E[Qwen3-ASR]
    C --> F[Parakeet]
    C --> G[Whisper]
    C --> T[TinyASR]
    C --> Q[GigaAM Multilingual v2 or GigaAM-Dev variants]
    D & E & F & G & Q & T --> H[Transcript]
    H --> I{Transcription style}
    I -->|Verbatim| J[Original text]
    I -->|Natural| K[Formatting]
    I -->|Clean| L{Text engine}
    L -->|Ukrainian with an editor selected| K
    L --> M[Apple Intelligence]
    L --> N[Local Qwen]
    M -->|Unsupported language| N
    K --> V[Optional exact spellings]
    M & N -->|Successful cleanup| V
    L -->|None or unavailable| J
    J & V --> O{Destination check}
    O -->|Verified editor| P[Insert at original selection]
    O -->|Uncertain| R[Offer manual Copy]
    O -->|Protected| S[Discard]
    O -->|Practice| T[Show in setup guide]
```

### Provider architecture

Define interchangeable Swift interfaces:

- `SpeechRecognitionProvider` — audio transcription and supported languages.
- `TextProcessingProvider` — formatting and cleanup.
- `ModelManager` — installation, availability, storage and lifecycle.
- `TextInsertionService` — system-wide text insertion.
- `DictationCoordinator` — recording, inference, cancellation and delivery.

Keep selected models warm and execute inference outside the main thread.

Check Apple Intelligence availability, supported languages and system model readiness. If Apple cannot process a transcript, use the configured local fallback. If no compatible fallback is installed, preserve the original transcription and display a nonblocking explanation.

Never redirect audio or text to a cloud service.

### System-wide insertion

- Use **Check Editor** to test focus and permission without recording or reading document text. When a supported browser initially reports only a window, [wait briefly for a stable web caret](adr/0076-browser-dictation-readiness.md). Each recording must verify its own destination before microphone start. Never redirect a pending dictation to a different field.
- Prefer direct Accessibility insertion after verifying the original window, field and selection.
- Target [Spotlight search](adr/0049-spotlight-focus.md) when it owns focus. If the panel closes, keep the text for Copy.
- In [Terminal, iTerm2, Ghostty and Rex](adr/0056-terminal-paste-feedback.md), paste one line into the original focused pane. Keep Copy in the menu when the pane redraws. Warn if focus moves. Leave Return to the user.
- Offer temporary paste with safe clipboard restoration when enabled, including in [verified Brave web fields](adr/0077-brave-web-fields.md). Check the resulting caret and never repeat an uncertain write.
- Preserve selections and normal replacement behavior.
- Reject secure password fields.
- Offer manual copying if focus changes or insertion fails.

## 5. Implementation roadmap and acceptance

| Phase | Deliverable |
|---|---|
| **1. Model evaluation** | Compare GigaAM, Qwen3-ASR, Parakeet and Whisper on mixed English–Russian recordings. Evaluate Apple Speech for available locales. |
| **2. Working MVP** | Menu bar application, microphone, global shortcuts, recognition and system-wide insertion. |
| **3. AI providers** | Interchangeable speech and text engines, Apple Intelligence integration and model management. |
| **4. Transcription styles** | Verbatim, Natural and Clean modes with language-aware fallback. |
| **5. Native experience** | Liquid Glass overlay, waveform, onboarding, permissions and settings. |
| **6. Optimization** | Performance tuning, compatibility testing and installable `.app` packaging. |

### What to test next

**Copy** keeps a pending result until it is copied, discarded, replaced or cleared on quit. [Copy Last](adr/0053-copy-last.md) keeps one phrase in memory for ten minutes. [History](adr/0058-encrypted-dictation-history.md) can keep up to 100 encrypted phrases on this Mac for one hour, one day or seven days. Both recovery options require separate consent. Dictation stays local. The app has no iCloud sync.

| Priority | User problem | Smallest useful experiment | Bean |
| --- | --- | --- | --- |
| 1 | “I closed my draft. Can I get that paragraph back?” | Check [History](adr/0058-encrypted-dictation-history.md) with bilingual search, copy, pause, expiry and deletion across launches. | `qxcj` |
| 2 | “It keeps spelling our product name differently.” | Check the [spelling pass](adr/0054-personal-vocabulary.md) with consenting bilingual speakers. Keep [decoder prompts](adr/0035-glossary-scope.md) experimental until they can avoid unspoken insertions. | `g2om` |
| 3 | “My code editor and my chat app need different settings.” | Check [app assignments](adr/0079-application-profiles.md) with code, chat and terminal editors. Compare the [delivery report](adr/0078-last-dictation-report.md) with each result. | `egi5` · `c2hd` |
| 4 | “Can my second Mac use the same terms?” | Evaluate optional iCloud sync for a chosen word list first. Consider selected history entries only under a separate switch after local deletion and expiry work reliably. [Sync proposal](adr/0047-icloud-sync.md) | `x9nk` |

The [Hex review](HEX-REVIEW.md#features-worth-testing-in-order) explains the inspiration and further experiments. Evaluate each with the same bilingual phrases, including identifiers, names and numbers. Protect the original transcript and keep ordinary dictation available offline.

### Performance targets

Use warmed models and five-second recordings on the reference M5 Max with 64 GB unified memory.

| Metric | Target |
|---|---:|
| Recording feedback | <100 ms |
| Natural transcription, median | <300 ms |
| Clean transcription, median | <800 ms |
| Idle CPU | <1% |
| Recognition memory | <4 GB |
| Network requests during dictation | Zero |

See [latency, memory and feedback measurements](BENCHMARKS.md#five-second-latency-and-memory) for results and remaining gaps.

### Verification

- Evaluate at least 100 English, Russian and mixed-language recordings.
- Target 95% correct-script retention for switched terms.
- Benchmark each speech and text engine independently.
- Test Apple Intelligence enabled, disabled, unavailable and unsupported-language scenarios.
- Verify automatic fallback preserves the original language and meaning.
- Test actual insertion in TextEdit, Safari, Chrome, Brave, Slack, Messages, VS Code, JetBrains IDEs, Spotlight, Terminal, iTerm2, Ghostty and Rex.
- Verify cancellation, clipboard restoration, permission denial, model failures and offline operation.

### Defaults

- Apple silicon only, starting with your M5 Max.
- Automatic English–Russian speech recognition.
- Natural transcription style.
- Independent voice and text engine selection.
- Apple Intelligence available as an optional local provider.
- No persistent audio. Saving final text in History requires explicit consent.
- Internet required only for initial model acquisition.
