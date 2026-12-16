# 0065. Keep editor checks separate from dictated text

## Status

accepted

## Date

2026-12-16

## Context

When [Secure Input](0062-secure-input-and-focused-controls.md) is active, several different problems prevent a safe recording. The old Check Editor message suggested the same remedy for all of them. Repeating the inspection to explain a result can describe a different field. A screenshot or a dump of Accessibility attributes can expose a private document.

## Decision

Use one manual focus inspection for the result and its explanation. Retain the reason for an unverifiable field while keeping the existing recording and insertion decisions. Derive the predicted delivery method from the same rule as the recording preview. Treat a check as a snapshot. Dictation always checks focus again.

Show the result in the nonactivating panel. Keep a recognized app name separate from the report and show it locally only for verified editors. Build report text from fixed categories and numeric app and OS versions. Exclude app and window names, bundle identifiers, paths, URLs, field contents, selection positions, clipboard data, audio and transcripts. A protected field reveals only the block and version information.

Review and copy require separate actions. Copy uses the [local clipboard writer](0011-clipboard-lease.md) only while idle with no paste in progress. The writer also rejects any explicit copy during a paste so it cannot interrupt restoration. Copying a report never consumes a pending dictation, populates recovery or changes settings. Dismissing or replacing the panel discards the inspection. The app never saves, logs or uploads the report.

## Consequences

Users can report a specific failure without sharing their document. A report describes the last check and cannot authorize a write. Clipboard managers can still observe an explicit copy. A terminal can hide a prompt without marking it as protected, so users must keep credentials out of dictation.
