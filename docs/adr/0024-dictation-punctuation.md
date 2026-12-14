# 0024. Share hesitation and measurement rules across transcription styles

## Status

accepted

## Date

2026-12-14

## Context

Natural needs to punctuate spoken starts without deleting words. Clean can delete approved fillers. In bilingual dictation the strings мм and um may be units. Removing them changes a measurement. A work item number can also come just before a hesitation.

## Decision

Use one deterministic classification for Natural and Clean. Preserve мм and um after a numeric token except for a recognized item label such as pull request or issue. Keep uppercase identifiers. In Natural, add commas at hesitation boundaries and a repeated opening word. Preserve all words and avoid adding internal commas across lines. Keep Verbatim unchanged and keep the approval boundary from ADR 0019.

## Consequences

The app and benchmark produce the same three style examples when the recognizer supplies the words and cleanup approves. Label-based rules cannot infer every intended unit or grammatical repetition. Test additions against numeric, multilingual and technical examples and allow Verbatim whenever the user needs original wording.
