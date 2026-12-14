# 0019. Constrain local text models to approving edits

## Status

accepted

## Date

2026-12-14

## Context

Free-form generative cleanup often translated or rewrote mixed speech. Validation discarded 60 of 100 results from the first combined run. Token membership alone could miss changes to identifiers or a repeated word serving a different purpose.

## Decision

Derive a candidate locally from the recognized words. Consider only bounded filler, consecutive repetition and interrupted restart deletions. Preserve identifiers, numbers, scripts and word order. Ask one eligible on-device text engine for an approval decision. Deliver only the locally constructed candidate on approval. Reject any other rewrite. If there are no edits to consider, use Natural formatting when an eligible editor is available. Preserve the raw transcript with an explanation if all eligible engines fail or are unavailable.

## Consequences

The processor contract now carries a proposed edit and returns a decision. Engine output never becomes dictated text. Keep the Apple and Qwen adapters, UI explanations and benchmark outcome counters aligned. Ambiguous restarts and complex reformulations can remain in the text.
