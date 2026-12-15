---
# talk-dirty-to-me-g2om
title: Try an explicit bilingual vocabulary for names and technical terms
status: in-progress
type: feature
priority: normal
created_at: 2026-12-14T17:20:43Z
updated_at: 2026-12-15T07:50:34Z
---

Take ADR 0035 from the trial to an evaluated product design. Make model support and term limits visible. Leave unrelated screen and document text alone.

- [x] Compare supported providers with and without a small user-entered list in Practice
- [ ] Measure missed names, false insertions and prompt echoes for multiple speakers
- [x] Preserve Verbatim and protect identifiers, paths and mixed-script terms
- [x] Include edit, deletion, migration and cancellation tests before adoption

Implement the whole-word spelling pass from ADR 0035 first. Compare a fixed transcript in Practice with and without user-supplied spellings. The earlier prompt trial in docs/HEX-MEASUREMENTS.md found unspoken insertions. Leave provider prompts and a multi-speaker prompt trial separate from this deterministic path.

49 native tests passed, including typing a bilingual spelling into Practice, comparing the before and after text, Cancel, edit, save, delete and window close. All seven provider selections use the same post-format pass. Eight focused core tests cover word boundaries, Verbatim and Clean fallback, equivalent names, damaged records and upgrading or removing the list. Evaluating synthesized voices separately from the consented live evaluation in xlqk.
