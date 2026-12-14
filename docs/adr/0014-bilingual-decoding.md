# 0014. Recognize speech in phrases when there is a pause

## Status

superseded by 0027

## Date

2026-12-14

## Context

In a 100-clip synthetic evaluation, Qwen3-ASR 1.7B retained 22 of 60 switched phrases when decoding whole clips. Adding a language prompt lost more Russian words. The recordings contain pauses which may be absent from real speech.

## Decision

Keep Qwen3-ASR 1.7B as the default. For open speech models, identify low-energy gaps of at least 80 ms between substantial voiced passages. Decode each passage in automatic language mode and join in order. Keep an uninterrupted clip intact. Expose continuous decoding for comparison and user choice.

## Consequences

Pauses can cost another decode and can break natural sentence context. The initial synthetic result was 60 of 60 with a warm median near 173 ms. Track continuous speech separately and require human recordings before claiming the quality target.
