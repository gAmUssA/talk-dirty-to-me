---
bump: patch
---

### Fixed

- Find more native and web editors, including fields with wrapped focus or a single range in a list. Verify direct edits and keep Copy available for uncertain delivery. See ADR 0044.
- Refresh typing access while the warning is visible. Reveal the running app in Finder and recheck access without losing a pending result. See ADR 0045.

### Added

- Use **Check Editor** in the waveform menu to test cursor detection and Accessibility without recording or writing text.
- Build a repeatable Apple Development package with `make development` and the local team ID.
