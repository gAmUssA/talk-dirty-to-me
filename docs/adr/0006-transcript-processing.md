# 0006. Keep speech selection separate from cleanup

## Status

accepted

## Date

2026-12-14

## Context

Mixed English and Russian input can be damaged by a single-language decoder or a generative rewrite. Users also want a direct transcript without a second model.

## Decision

Default to bilingual Qwen3-ASR 1.7B and Natural formatting. Verbatim returns recognizer text unchanged. Natural adjusts spacing, capitalization and final punctuation without translation. Clean tries an eligible local processor. Automatic tries on-device Apple Intelligence first for supported languages, then installed Qwen. Allow disabling that fallback. Validate cleaned output before delivery.

## Consequences

An unavailable, failing or unsafe cleanup result keeps the original transcript and shows an explanation. English and Russian Apple Speech operate as separate, explicitly selected locales. Re-evaluate Apple language support on the running system.
