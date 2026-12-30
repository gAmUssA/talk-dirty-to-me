# 0083. Resolve one language for each TinyASR recording

## Status

accepted

## Date

2026-12-30

## Context

Version 10 of the TinyASR C API needs one concrete language before decoding. Short stretches of audio often give the detector too little speech. Provisional words can change, and users can override the keyboard language until they stop.

## Decision

Keep [the existing keyboard and override rules](0081-keyboard-language.md). Explicit English, Russian and Ukrainian select `en`, `ru` and `uk` directly. In Auto, run TinyLID with Silero voice detection on the first 30 seconds of speech in the completed recording and restrict its candidates to those three codes. If it finds no speech, return the usual silence error. Use one file decoder for the recording, feed bounded blocks and honor cancellation between calls. Pass the resolved language to text processing, including the Ukrainian Clean safeguard. Keep detection local to the request.

Reuse [speech preparation](0080-prepare-speech-during-recording.md) and the serialized model lifetime in LocalEngines. Never split TinyASR at language pauses or insert partial text. Use preference revision 12 only when TinyASR is selected or stored in a profile. Leave older records and the default engine unchanged.

## Consequences

A manual correction covers the entire recording. Language detection costs time only in Auto. Detection can choose the wrong language, especially on short or mixed speech. Users can choose an explicit hint or switch models. Older builds cannot read revision 12. Removing all TinyASR profile references and switching engines restores the applicable earlier revision.
