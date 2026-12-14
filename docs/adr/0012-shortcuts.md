# 0012. Register only explicit global shortcuts

## Status

superseded by 0023

## Date

2026-12-14

## Context

Dictation should be available while another application owns focus. A global keyboard event tap would receive unrelated keys and require broader input monitoring permissions.

## Decision

Use RegisterEventHotKey with selectable presets and a single Carbon application event handler. Pair press and release events, discard repeats, and register plain Escape only while dictating. Keep a menu bar alternative. If a new registration fails, keep the previous shortcut and report the conflict.

## Consequences

Toggle and hold modes share the same session. Shortcuts already used by the system or another app can be unavailable. There is no background key logging. Verify keyboard layouts and editor-specific behavior with user permission.
