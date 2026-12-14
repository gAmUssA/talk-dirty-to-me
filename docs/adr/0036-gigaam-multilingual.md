# 0036. Offer GigaAM Multilingual v2 in the main app

## Status

superseded by 0037

## Date

2026-12-14

## Context

[The comparison](../HEX-MEASUREMENTS.md) found that GigaAM Multilingual v2 kept more English terms inside Russian sentences than the existing recognizers. Its English hint helped with spelling and hurt Russian-only accuracy. The separate [trial](0030-isolated-dictation-trials.md) cannot install a model for dictation. The app's MLX loaders require different file formats.

## Decision

Offer the [Q8_0 model](https://huggingface.co/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/tree/900498822f139362454a97a487a9e9778ca57b01) as `gigaam`. Recommend it for mixed English and Russian on the Speech, AI Models and Storage pages. Preserve initial and saved selections. Extend [local model storage](0005-model-storage.md) with one verified GGUF file. Use the same installer, folder selection and removal policy as other downloads. The app never searches the trial directory.

Use the checksum-pinned [transcribe.cpp 0.6.0](https://github.com/handy-computer/transcribe.cpp/releases/tag/v0.6.0) Apple framework in the native targets. Keep core tests and the model tool independent of the framework. The existing inference actor owns a single speech model. Disable runtime logging, load weights into memory for removable storage, run one session per request and discard cancelled output.

Extend [language selection](0021-language-choice.md) with optional English and Russian hints. Unhinted multilingual recognition is the starting mode. Pass whole recordings to this decoder. Preserve [pause detection](0027-speech-context.md) for the other engines. Save preference schema 4 for GigaAM and schema 3 for selections older versions understand. Accept existing records and reject unknown revisions without resetting them.

## Consequences

The app and benchmark need the bundled framework. The model is a separate 828 MB download. Changing to a previous engine before downgrading restores a compatible preference record. Existing installs and the standalone trial remain independent. The evidence supports a recommendation for this language pair. Wider language coverage and results on spontaneous speech still need evaluation.
