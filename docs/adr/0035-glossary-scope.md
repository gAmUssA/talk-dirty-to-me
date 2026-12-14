# 0035. Limit vocabulary hints to an explicit list and supported speech paths

## Status

proposed

## Date

2026-12-14

## Context

The [local comparisons](../HEX-MEASUREMENTS.md) found different effects for each engine. A fixed glossary helped with technical names on synthetic speech. Even unrelated Latin words changed the recognition of bilingual phrases. Supplying frequent words produced insertions that the speaker had not read. Some small-model decodes echoed most of the input list.

## Proposal

Start with a user-edited list of names, spelling and optional explicit aliases. Leave it off by default. Never infer entries by watching edits, the screen or other apps. Any saved list needs a separately reviewed versioned data contract, deletion path and migration tests before implementation.

Have each provider declare whether it accepts vocabulary, with its own serialization and length bounds. Bind the chosen revision of the list to the same request as the model and language. An unsupported provider gets a clear explanation. The recognition pipeline should validate the input signal first. A likely prompt echo should trigger a retry without hints or an explicit failure. Never insert the suspected echo.

Keep Verbatim untouched. Offer an optional exact whole-word spelling pass for Natural and Clean. Preserve identifiers, URL components and mixed-script tokens unless the user has supplied an exact replacement. Keep text corrections independent of model prompting so they can be evaluated separately.

## Evaluation before adoption

Compare empty, unrelated and relevant lists on the same clips. Include silence, partial words, near misses, long prompts, genuine spoken glossary entries and cases where two candidates sound alike. Record unintended inserts, casing, exact retention, latency and word errors for each engine. Repeat with multiple consenting speakers and both switch directions. The experimental trial uses a fixed list only. This proposal makes no change to production preferences or speech behavior.
