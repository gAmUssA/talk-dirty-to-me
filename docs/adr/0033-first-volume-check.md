# 0033. Explain the first external model check before accessing the drive

## Status

accepted

## Date

2026-12-14

## Context

The model tool can configure a directory on a removable drive before the app has launched. macOS can ask the separately signed app to allow folder access when it inspects that directory. Previously the request could interrupt the first screen, with no explanation of which files were needed.

## Decision

On an unfinished first run with a saved path below `/Volumes/<name>`, defer the app's model inventory until the person requests a drive check in Speech or Storage, or selects a folder. Show the saved path, the purpose of the check and the possibility of a macOS prompt. Keep Apple availability checks separate. Continue scanning the default local folder normally.

The model library owns a transient pending drive name. Constructing the coordinator initializes it before automatic refreshes. The explicit inventory action clears it and runs the usual [folder and model checks](0016-model-folder-access.md). Selecting a folder reconfigures the library. A pending check never counts as a ready model or grants access. Closing or skipping the guide leaves a pending check available in Storage. Subsequent launches after completing setup resume normal inventory checks.

## Consequences

There is no new preference, bookmark or access grant. The additional action appears only for a preconfigured mounted-volume path. macOS remains responsible for the access prompt. The check cannot predict permissions for every possible protected path or resolve an alias without accessing it.
