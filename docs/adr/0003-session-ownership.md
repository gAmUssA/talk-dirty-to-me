# 0003. Give each dictation one owner and one destination

## Status

accepted

## Date

2026-12-14

## Context

Audio authorization, a key release and inference can finish in different orders. A completion that arrives after cancellation could otherwise insert into a different document.

## Decision

One main-actor coordinator owns the request, settings snapshot and destination. A state machine gives each request a unique identity. A recording yields mono 16 kHz floating-point samples. Providers return text or a typed failure. Delivery must still belong to the active request.

## Consequences

Audio and text stay in memory. Escape invalidates outstanding work immediately. A slow model can finish later but its result must be discarded. The benchmark and app share the same conversion and processing rules.
