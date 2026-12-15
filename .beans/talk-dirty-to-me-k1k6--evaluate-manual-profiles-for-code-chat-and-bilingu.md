---
# talk-dirty-to-me-k1k6
title: Evaluate manual profiles for code, chat and bilingual dictation
status: completed
type: feature
priority: normal
created_at: 2026-12-14T17:20:43Z
updated_at: 2026-12-15T08:01:18Z
---

Start from the controls people change together. Try a named combination of speech model, language hint and cleanup style.

- [x] Prototype an explicit profile picker in the waveform menu
- [x] Keep each recording on the settings active when it started
- [x] Show the selected profile and a clear fallback if a model is missing
- [x] Consider optional app-specific rules only after testing the manual switch

Use explicit, named profiles for model, language and style, plus a first-run bilingual route to GigaAM Multilingual. Show the current match and explain missing models before switching. Keep per-app automation deferred. Reuse the existing controller and snapshot contract.

## Summary of Changes

Settings and the waveform menu switch up to eight named combinations of speech model, effective language and style. The Welcome action selects GigaAM and Multilingual in one save. Seven failed assertions revealed a race between two inventory checks. Waiting for the latest scan fixed it and confirmed missing models leave the active profile alone. Checked the native UI and a simulated disconnected model folder. `make lint` and `make test` passed with 107 core and 55 native tests. Reconsider app-specific defaults only after real-world profile use. ADR 0055 defers observing apps and stores no app mapping.
