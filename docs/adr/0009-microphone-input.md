# 0009. Bound microphone capture and normalize after release

## Status

accepted

## Date

2026-12-14

## Context

The app needs quick feedback, selectable input and reliable cancellation. Continuous transcription would consume GPU while the person is speaking. A microphone can run at a different rate from a model.

## Decision

Request microphone access in response to a user action. Use an AVAudioEngine input tap on the selected Core Audio device. Store at most one minute of mono samples in memory and meter the actual signal. Stop at the limit. Convert once after the recording to 16 kHz float PCM and adapt to the Apple analyzer format when needed.

## Consequences

No recording is written to disk. Idle capture is off. An input change or device loss must end the current recording safely. The one-minute limit bounds memory and latency, while the user sees words only after release.
