# 0067. Select Russian developer models independently

## Status

accepted

## Date

2026-12-18

## Context

[GigaAM-Dev and its 10K variant](https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/tree/102584fc3d286fb9bbfdffdec223141fe8000a2f) tune a Russian and English v4 decoder for technical terms. Our [comparison](../GIGAAM-DEV.md) found better spelling than stock v4 on Russian developer prompts and more errors on general bilingual speech. The two files share a revision, size and decoder variant. A filename or a variant check alone cannot distinguish them.

## Decision

Extend [0037](0037-static-gigaam-runtime.md), [0038](0038-gigaam-long-recordings.md) and [0055](0055-manual-dictation-profiles.md). Give each optional download a stable ID, separate folder, byte count and SHA-256 in the catalog. After verification, require the selected model’s decoder variant. Key the warm model by ID. Use the existing static Metal decoder and long-recording policy. Pass no language hint to either v4 model. Preserve the saved hint and pause choice for models that use them.

Keep Qwen3-ASR 1.7B as the initial selection and Multilingual v2 as the bilingual recommendation. Label 10K experimental. Switching, downloading and saving a profile remain separate actions. The app loads no external model code and adds no automatic spelling rules.

## Consequences

[Preference revision 8](../../Sources/DictationKit/STATE.md#preferences) applies when either the current selection or a saved profile names a Dev model. Switching away and removing those profiles restores the minimum revision for the remaining settings. Downloads alone leave preferences compatible with older builds. Users can keep either or both 255 MB files alongside Multilingual v2.
