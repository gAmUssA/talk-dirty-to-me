# 0008. Separate reproducible benchmark fixtures from real speech

## Status

accepted

## Date

2026-12-14

## Context

A synthetic phrase can test routing and measurement without recording a person. It cannot represent natural pauses, accents or code-switching. Short warm-provider timings and startup costs answer different questions.

## Decision

The native benchmark reads version 1 manifests of local clips with IDs, language groups, references and optional switched terms. Warm each engine first. Measure transcription and cleanup separately, use word-level edit distance, and count a switched term only when its tokens appear in the original script. Report timing distribution and counts without printing the corpus.

## Consequences

Use the same model store and conversion path as the app. Compare recordings with the same provenance and separate generated fixtures from human acceptance results. Keep recordings outside source control. Changes to scoring or fixtures need a fresh baseline.
