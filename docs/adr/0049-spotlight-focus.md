# 0049. Resolve Spotlight before the editor behind it

## Status

superseded by 0074

## Date

2026-12-14

## Context

Spotlight can own keyboard focus while the previous application still exposes an editor. Asking that application first risks sending a search to a draft or a shell. Enumerating running search processes would also find inactive panels.

## Decision

Supersede [0044](0044-editor-focus.md). On a dictation or **Check Editor** request, read the system [focused element](https://developer.apple.com/documentation/applicationservices/kaxfocuseduielementattribute) and [focused application](https://developer.apple.com/documentation/applicationservices/kaxfocusedapplicationattribute). Give the element owner precedence. Allow only `com.apple.Spotlight` to override the foreground process. If focus information conflicts with an ordinary foreground app, offer Copy. Never continue to the editor behind an unresolved panel.

Keep the prior control checks. Ask an Electron renderer to expose accessibility when needed. Follow explicit focus links, verify ownership and inspect up to 32 ancestors for protected input. Never search siblings or read field contents. Check the process again after inspection. For Spotlight require a focused text control in a window. Prefer selection replacement with a writable selection. A search field lacking a setter can use the optional paste route under [0050](0050-terminal-paste.md).

## Consequences

Dismissing Spotlight, changing fields or switching applications during recognition cannot redirect the transcript to the new target. Ambiguous ownership can still require Copy. Background services, unrelated overlays and ordinary read-only controls gain no permission to receive text. No window list, screen capture or persistent focus history is required.
