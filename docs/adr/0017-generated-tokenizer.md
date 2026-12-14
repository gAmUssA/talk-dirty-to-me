# 0017. Verify the generated Qwen tokenizer before reuse

## Status

superseded by 0020

## Date

2026-12-14

## Context

The pinned speech loader writes a tokenizer cache into both Qwen model directories. Its JSON key order varies between runs. Accepting any file under this name would let a redirect or an unrelated vocabulary bypass verification.

## Decision

Allow a missing tokenizer so MLX can generate one from verified inputs. On subsequent loads allow only a bounded regular file. Compare the SHA-256 digest of its sorted, unescaped-slash JSON representation against the expected tokenizer for the pinned models. Reject links, extra weights and unrecognized files.

## Consequences

First load after launch includes normalization. Both current model sizes produce the same canonical digest. Re-evaluate the digest and generation path on model or library updates. Keep model verification off the main actor.
