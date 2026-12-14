# 0001. Use a native menu bar application on Apple silicon

## Status

accepted

## Date

2026-12-14

## Context

The app must record while another application owns the keyboard. A document-based window would compete with the destination for focus. The target is macOS 15 and later on Apple silicon.

## Decision

Use Swift 6, an AppKit status item and nonactivating panel, and SwiftUI for content and settings. Use AVFoundation for audio. Gate SpeechAnalyzer, Foundation Models and Liquid Glass by OS and capability.

## Consequences

We can manage focus and application permissions directly. Each newer framework needs an older-system path. Keep view state on the main actor and hand inference off to isolated workers.
