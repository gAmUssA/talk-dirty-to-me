# 0022. Load Parakeet at its inference precision

## Status

accepted

## Date

2026-12-14

## Context

MLX Audio transcribes with BF16. Its default F32 Parakeet loader holds the original and converted tensors at startup. The benchmark process peaked at 6.53 GB on the M5 Max. A local conversion cache would introduce another writer, a new file format and extra disk use.

## Decision

Pin [the BF16 conversion](https://huggingface.co/fiorelorenzo/parakeet-tdt-0.6b-v3-mlx-bf16/tree/b75efa09c5f4ed4a7b2fa75cddb055cb48ab271d) of [NVIDIA Parakeet via MLX Community](https://huggingface.co/mlx-community/parakeet-tdt-0.6b-v3/tree/ed2b7e8c15f9aaa0b5772e2efb986255eaef7e15). Require the same configuration and vocabulary hashes. All 697 tensor names and shapes matched. Every one of the 627,052,166 values matched round-to-nearest-even conversion. The loader reads the vocabulary from the configuration.

## Consequences

The revision directory changes under ADR 0005. Leave any old files intact. Users of the prototype can install the new revision from Storage. Speech-only peak footprint fell to 2.94 GB. All three runs preserved the same word edit counts and 59 of 60 switched phrases. Repeat the comparison before adopting another conversion.
