# 0029. Reject short transients and steady noise before recognition

## Status

accepted

## Date

2026-12-14

## Context

A key tap or a brief static recording reached recognizers as valid audio. On generated inputs, Whisper returned words for an impulse and Qwen3-ASR 1.7B returned a character for static. A fixed loudness threshold rejected two quiet human clips.

## Decision

Extend ADR 0009. In the shared speech provider, check the original 16 kHz clip before selecting a decoder. Require at least 100 ms of audio. Estimate the background from the tenth percentile of 10 ms frame power. Require eight full frames above both 0.0001 RMS and 1.6 times that background RMS. Return the existing silence error on failure. Leave the samples and transcript unchanged.

## Consequences

The check rejected all seven generated negative controls. It kept 477 read-speech samples, 300 synthetic phrases and two short words. This is a heuristic. Changing noise or music may pass. Very short or quiet utterances may still fail. Test both classes of audio before adjusting the threshold.
