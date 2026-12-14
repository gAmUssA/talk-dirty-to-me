# 0038. Keep GigaAM sentence context and restart at pauses in long recordings

## Status

accepted

## Date

2026-12-14

## Context

The [linked decoder](0037-static-gigaam-runtime.md) handles long inputs in [25-second windows](https://github.com/handy-computer/transcribe.cpp/blob/fcdf11ce393741db1bf7a84c9d3b6d74c6684866/src/arch/gigaam/model.cpp#L90-L95). In one minute of repeated English, Russian and mixed speech, a single session retained one of eight repetitions of “Friday”. Splitting every short sentence at pauses also hurt recognition. See the [long recording checks](../BENCHMARKS.md#long-recordings).

## Decision

Keep recordings up to 25 seconds intact. For longer GigaAM input, split at the midpoint of at least 250 ms of near silence (frame RMS at most 0.0001). Only for pieces still over 25 seconds, also consider 400 ms of quiet (RMS at most 0.001). Measure 10 ms frames. Require a half-second span, 30 frames above the respective threshold and at least one audible sample on each side. Keep every sample in order. Leave uninterrupted speech to the decoder.

Each piece uses a fresh session, the same loaded model and the original language hint. Check cancellation between pieces and before returning. Join the text once before applying the chosen style. This works independently of the [MLX pause preference](0027-speech-context.md).

## Consequences

Long dictation with pauses can recover words lost at language switches. Each restart costs time and discards preceding context. Continuous speech can still lose words. Retest the short corpus and long controls whenever the window size, audio thresholds or decoder change.
