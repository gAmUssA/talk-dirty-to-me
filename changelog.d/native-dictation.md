---
bump: minor
---

### Added

- Dictate in English and Russian from the macOS menu bar. Toggle recording with ⌥ Space, hold a configurable shortcut to talk, or press Escape to cancel. A waveform panel leaves the editor focused. See ADRs 0001–0003, 0009, 0012–0013, 0023 and 0029.
- Choose Qwen3-ASR, Parakeet, Whisper Turbo or an available Apple Speech language. Select a model folder on the Mac or an external drive and verify downloads before use. See ADRs 0004–0005, 0014, 0016–0018, 0020–0022 and 0027.
- Choose Verbatim, Natural or Clean. Apple Intelligence and local Qwen can review cleanup edits. Keep original words when processing is unavailable. See ADRs 0006–0007, 0019 and 0024.
- Replace a selection through Accessibility or use an optional temporary paste. Protected fields block delivery. Uncertain destinations offer manual copy. See ADRs 0010–0011, 0025 and 0028.
- Build a locally signed Apple silicon app and run offline benchmarks for the speech and cleanup engines. See ADRs 0008, 0015 and 0026.
