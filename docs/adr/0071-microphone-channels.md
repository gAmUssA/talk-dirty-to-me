# 0071. Keep one microphone channel per recording

## Status

accepted

## Date

2026-12-23

## Context

Multi-input audio interfaces can put a microphone on channel 2 while channel 1 carries silence, another speaker or loopback audio. Mixing or choosing the loudest channel could record a source the user did not choose.

## Decision

Keep [bounded mono capture](0009-microphone-input.md). Resolve the selected Core Audio device, including the system default, when opening the engine. Bind a single channel to that device for the recording. Use channel 1 unless the user has chosen another. [Preference revision 9](../../Sources/DictationKit/STATE.md#preferences) saves nondefault choices by device UID.

Only a requested Check Input can meter every channel. Show levels and peaks for up to ten seconds, never collect a recording in that mode and release the input before dictation. Close the check when its view goes away or the application becomes inactive.

Warn after three seconds of consecutive digital zeros. Any finite nonzero sample clears the warning. Stop on a stalled stream, lost device, invalid sample or changed format.

## Consequences

People can identify a working channel while hearing several inputs. The app never selects a different speaker based on volume. A missing channel requires a new choice. A quiet room or muted interface that still produces nonzero samples will not trigger the digital silence warning.
