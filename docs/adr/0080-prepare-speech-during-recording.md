# 0080. Prepare the selected speech model during recording

## Status

accepted

## Date

2026-12-29

## Context

The first phrase after an [app profile](0079-application-profiles.md) switch can spend more time loading weights than recognizing speech. Keeping multiple models open would increase memory use. Loading on app activation would require tracking activity outside dictation. Waiting for the load before recording could miss the first words.

## Decision

After capture and the recording indicator have started, the [session](0003-session-ownership.md) can offer its resolved settings to the model library. Include the return to the default in an unassigned app. Skip Practice, paused or absent assignments, Apple Speech, unavailable models, active loads and transfers.

Use the [existing serialized loader](0037-static-gigaam-runtime.md) and its single recognizer. Verify weights as usual. Leave the cleanup model alone. Only a full load can mark a model as failed or clear that state. Report an early load error and let recognition check availability again.

## Consequences

A short recording can still wait for the rest of a load. Escape cancels the request immediately. The library can finish caching weights without receiving audio, editor details or text to insert. Closing the library cancels preparation and waits for the engine to retire. No new model files, settings or background observers are needed.
