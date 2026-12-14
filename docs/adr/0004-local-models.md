# 0004. Load open models from verified local directories

## Status

accepted

## Date

2026-12-14

## Context

Bilingual dictation needs local models, independent of the languages supported by Apple. Automatic hub loading can contact a server at dictation time, including for a missing Whisper tokenizer.

## Decision

Use MLX Audio Swift 0.2.2 for Qwen3-ASR, Parakeet and Whisper. Use MLX Swift LM 3.33.0 for Qwen3 cleanup, MLX Swift 0.33.1 for arrays and Swift Transformers 1.4.0 for tokenization. Resolve only local directories during inference. Pin repositories, revisions, sizes and SHA-256 digests in Models.json. Include OpenAI tokenizer files for Whisper.

## Consequences

Only explicit installation can fetch model data. The app needs several gigabytes of writable storage and a Metal-capable Mac. Review versions and model metadata together before each release and rerun offline tests. Keep the chosen speech and text models warm and release superseded instances.
