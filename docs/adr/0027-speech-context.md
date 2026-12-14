# 0027. Preserve sentence context through ordinary pauses

## Status

accepted

## Date

2026-12-14

## Context

The first detector split 60 human mixed-language recordings into 287 parts. On Qwen3-ASR 1.7B that cost words. Continuous decoding helped these speakers but lost most language changes in the short synthetic phrases. A fixed English or Russian hint also hurt the other language.

## Decision

Supersede ADR 0014. Use 10 ms frames at 16 kHz. In automatic phrase mode, cut only between substantial voice spans. For Qwen3-ASR 1.7B use 600 ms below 0.003 RMS or 80 ms near silence at 0.00003 RMS. Use 300 ms and 0.0001 for the other open engines. Keep every sample. Leave Apple Speech, explicit languages and continuous mode alone.

For a single intact utterance in automatic Qwen 1.7B phrase mode, use the pinned decoder’s `Mixed` prompt prefix. Multiple segments each get independent language detection. The app and file benchmark use the same immutable speech request.

## Consequences

The prefix is an empirical hint, with no locale guarantee. Recheck it on every model or library update. Read speech improved on the [recorded comparisons](../BENCHMARKS.md), with a smaller effect on monolingual errors. Uninterrupted code-switching still needs human review. Turning off pause detection also disables the hint.
