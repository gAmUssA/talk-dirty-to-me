# 0030. Compare new speech runtimes in a separate local benchmark

## Status

accepted

## Date

2026-12-14

## Context

The [Hex investigation](../HEX-REVIEW.md) found promising bilingual models outside the current MLX catalog. Language coverage alone does not establish how well a decoder handles English names inside Russian speech. Installing a new engine in the main app would change its dependencies, model verification and signed bundle before we had evidence from its intended speaker.

## Decision

Use a separate, locally signed trial for this evaluation. Give it its own application identifier and microphone consent. One explicit recording or a labeled sample produces one validated 16 kHz mono clip. Run the selected app recognizer and a set of experimental decodes in sequence on those samples. Apply Natural formatting and keep the results in memory.

Compare GigaAM v4 with Multilingual v2, compare automatic with English conditioning on the same Multilingual v2 weights, or compare Whisper Turbo with and without a fixed glossary. An optional combined run uses all five configurations without recording twice. Discard the samples when the comparison ends. No language or vocabulary result feeds into the app.

Pin the trial to [transcribe.cpp at e5570b1](https://github.com/anomalyco/transcribe.cpp/tree/e5570b1e4584eacfb075d245366dc22a940e0f6e) and check all three external model files by size and SHA-256. Leave [the app's model contract](0004-local-models.md), shortcuts, permissions and defaults intact. The trial has no editor access, automatic insertion, background capture, downloads or transcript history.

## Consequences

The speaker can compare the same utterance without replacing the working build. The extra app needs separate permission for a live recording and access to the external drive. A trial result does not authorize production adoption. A new provider would need its own decision, tests for the model lifecycle and a representative bilingual evaluation.
