# 0016. Identify missing access separately from missing models

## Status

accepted

## Date

2026-12-14

## Context

The command-line setup tool could read the external drive while a newly signed app could only see metadata. File sizes alone gave a false Ready indication. Duplicating the models locally would consume space and violate the chosen storage location.

## Decision

Have ModelStore classify each model as available, missing, damaged or inaccessible before use. Check directory enumeration and declared file metadata. Verify integrity on first load. Offer the macOS folder picker for explicit access to the configured directory. Keep the existing path record and respect system decisions.

## Consequences

The app, model tool and benchmark share one inventory check. The user can approve a folder or choose another one. A denied request never triggers a download or storage fallback. Recheck on activation and after an explicit refresh.
