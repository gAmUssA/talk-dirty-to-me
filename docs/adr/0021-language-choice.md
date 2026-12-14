# 0021. Bind language selection to each recognition request

## Status

accepted

## Date

2026-12-14

## Context

A language hint that helps one language can damage the other. Qwen and Whisper accept explicit language selection. The current Parakeet decoder only reports the supplied language as metadata. Each Apple Speech asset has its own locale.

## Decision

Expose the supported language choices through the speech contract. Default to automatic English and Russian on the open engines. Permit a single-language override for Qwen or Whisper. Keep Parakeet automatic and Apple Speech locale-specific. Capture the effective language and pause setting with each session. Reuse the loaded model across those choices.

## Consequences

The UI displays only supported choices. The app and benchmark pass one immutable request into the provider. Preferences schema 3 adds an optional language override and upgrades legacy or version 2 preferences with no override. Model locations and evaluation files keep their own revisions.
