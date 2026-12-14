# 0020. Hash the pinned vocabulary without re-encoding it

## Status

accepted

## Date

2026-12-14

## Context

This supersedes ADR 0017. Full JSON re-encoding produced two SHA-256 values for unchanged generated tokenizers during repeated probes. The loader writes vocabulary and merges verbatim. Only the objects in the added_tokens list vary in key order.

## Decision

Retain the previous size, file type, directory and digest checks. Hash all loader-produced bytes in order, replacing only the added_tokens array with sorted, slash-preserving JSON. Require the pinned loader’s field delimiter. Verify against one digest shared by both current models. Never modify the user’s file.

## Consequences

Verification avoids reparsing the large Unicode vocabulary. The check depends on the pinned generator’s serialization format. Test reordered properties, altered data and real model directories on every generator update.
