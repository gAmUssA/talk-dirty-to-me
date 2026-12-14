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
| **Qwen3-ASR 1.7B** | Default bilingual candidate |
| Qwen3-ASR 0.6B | Lightweight alternative |
| NVIDIA Parakeet TDT v3 | High-speed recognition |
| Whisper Large v3 Turbo | Multilingual compatibility |
| **Apple Speech** | Native, on-device Apple transcription |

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
| Bilingual | Qwen3-ASR 1.7B | Qwen3 1.7B |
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
| Cancel | Press Escape to discard |

### Transcription styles

| Style | Example output |
|---|---|
| **Verbatim** | ну эээ давай давай проверим этот pull request и um merge it tomorrow |
| **Natural** (default) | Ну, эээ, давай, давай проверим этот pull request и, um, merge it tomorrow. |
| **Clean** | Давай проверим этот pull request и merge it tomorrow. |

Verbatim preserves recognized speech. Natural applies punctuation, capitalization and spacing. Clean additionally removes fillers, repetitions and abandoned phrases through the selected text engine.

All modes preserve language switching, technical terminology and original scripts.

### Settings

The Models settings screen provides independent selectors and clear availability indicators.

```text
AI Models

Speech recognition
  Engine                Qwen3-ASR 1.7B        ▾
  Languages             English + Russian     ▾
  Status                ● Ready

Text processing
  Engine                Apple Intelligence     ▾
  Fallback              Qwen3 1.7B             ▾
  Style                 Clean                  ▾

Model management
  Apple Speech          System managed
  Apple Intelligence    Available
  Qwen3-ASR 1.7B        Installed
  Qwen3 1.7B            Download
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
| Open speech models | MLX Audio Swift |
| Apple speech recognition | SpeechAnalyzer |
| Open text models | MLX Swift LM |
| Apple Intelligence | Foundation Models |
| Acceleration | Metal, MLX and Apple-managed inference |
| Text insertion | Accessibility API and clipboard fallback |
| Persistence | UserDefaults and Application Support |
| Build | Xcode and Swift Package Manager |

```mermaid
flowchart TD
    A[Global shortcut] --> B[Audio capture]
    B --> C{Speech engine}
    C --> D[Apple Speech]
    C --> E[Qwen3-ASR]
    C --> F[Parakeet]
    C --> G[Whisper]
    D & E & F & G --> H[Transcript]
    H --> I{Transcription style}
    I -->|Verbatim| J[Original text]
    I -->|Natural| K[Formatting]
    I -->|Clean| L{Text engine}
    L --> M[Apple Intelligence]
    L --> N[Local Qwen]
    M -->|Unsupported language| N
    J & K & M & N --> O[Text insertion]
    O --> P[Focused application]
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

- Prefer direct Accessibility insertion.
- Fall back to simulated paste with safe clipboard restoration.
- Preserve selections and normal replacement behavior.
- Reject secure password fields.
- Offer manual copying if focus changes or insertion fails.

## 5. Implementation roadmap and acceptance

| Phase | Deliverable |
|---|---|
| **1. Model evaluation** | Native benchmark comparing Apple Speech, Qwen3-ASR, Parakeet and Whisper on mixed English–Russian recordings. |
| **2. Working MVP** | Menu bar application, microphone, global shortcuts, recognition and system-wide insertion. |
| **3. AI providers** | Interchangeable speech and text engines, Apple Intelligence integration and model management. |
| **4. Transcription styles** | Verbatim, Natural and Clean modes with language-aware fallback. |
| **5. Native experience** | Liquid Glass overlay, waveform, onboarding, permissions and settings. |
| **6. Optimization** | Performance tuning, compatibility testing and installable `.app` packaging. |

### Performance targets

Measured on your M5 Max with 64 GB unified memory using warmed models and five-second recordings.

| Metric | Target |
|---|---:|
| Recording feedback | <100 ms |
| Natural transcription, median | <300 ms |
| Clean transcription, median | <800 ms |
| Idle CPU | <1% |
| Recognition memory | <4 GB |
| Network requests during dictation | Zero |

These are targets pending measurement.

### Verification

- Evaluate at least 100 English, Russian and mixed-language recordings.
- Target 95% correct-script retention for switched terms.
- Benchmark each speech and text engine independently.
- Test Apple Intelligence enabled, disabled, unavailable and unsupported-language scenarios.
- Verify automatic fallback preserves the original language and meaning.
- Test actual insertion in TextEdit, Safari, Chrome, Slack, Messages, VS Code, JetBrains IDEs, Terminal and Rex.
- Verify cancellation, clipboard restoration, permission denial, model failures and offline operation.

### Defaults

- Apple silicon only, starting with your M5 Max.
- Automatic English–Russian speech recognition.
- Natural transcription style.
- Independent voice and text engine selection.
- Apple Intelligence available as an optional local provider.
- No persistent audio or transcript history.
- Internet required only for initial model acquisition.
