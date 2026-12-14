# 0031. Use the settings window for first-run setup

## Status

accepted

## Date

2026-12-14

## Context

The first launch needs to explain the shortcut, models, styles and permissions. A separate wizard with its own preferences would disagree with the menu and Settings when a model finishes downloading or a shortcut fails to register. Some people want to try the examples before granting access.

## Decision

Present a guided route in the single settings window. Reuse the preferences controller, model library and existing installation actions. Show model readiness and permission state independently. Only a deliberate user action may download a model or request access.

Keep the current step in memory and reuse the existing `onboardingComplete` flag. Finish and Skip setup save completion. Closing the window leaves the flag alone. A saved completion suppresses automatic presentation. The menu and Overview can reopen the guide with the current choices. Unreadable preferences retain the existing recovery path.

## Consequences

Changes take effect in the rest of the app immediately. There is no second settings record or migration. A user can finish with missing permissions or a disconnected drive and return later. Completion describes the tour, not microphone or model readiness.
