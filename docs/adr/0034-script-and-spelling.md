# 0034. Report aligned script preservation separately from exact terms

## Status

accepted

## Date

2026-12-14

## Context

The plan asks how often switches preserve the intended script. The existing benchmark counts exact normalized terms, so a spelling mistake in the right alphabet fails that check. The public mixed read set includes numerals and mixed-script endings among its marked terms. Treating every mark as a simple English word obscures these differences.

## Decision

Keep the [existing evaluation](0008-evaluation.md), its serialized scores and its exact-match acceptance target unchanged. In the separate research analysis also report a diagnostic for marked terms composed entirely of Latin letters after tokenization. Align the full reference and output with unit-cost word edits. Prefer exact diagonal matches, then substitutions, then reference deletions and output insertions on ties. The alignment uses no language labels.

A marked phrase passes the script diagnostic when each reference token maps to a consecutive all-Latin output token at one occurrence of the phrase. Omitting a word fails. Count a repeated mark once per clip. Report the denominator, the exact result on the same subset and sensitivity to tie handling. Test with spelling errors, deletions, insertions, repeated words, wrong alphabets and mixed-script endings.

## Consequences

A different English word may pass the script diagnostic. It still fails exact matching and contributes to word error rate. These figures describe a single reader, cannot establish the intended user's comprehension or live accuracy, and do not affect decoder selection, formatting or persisted app state.
