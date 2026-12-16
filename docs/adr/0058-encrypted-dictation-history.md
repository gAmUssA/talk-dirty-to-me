# 0058. Keep a short, encrypted history on this Mac by request

## Status

accepted

## Date

2026-12-15

## Context

[Copy Last](0053-copy-last.md) loses the previous phrase after a second successful dictation or quit. Recovering several drafts requires retaining sensitive text across launches. A plaintext search index, shared model folder or backup could keep content after removal.

## Decision

Adopt the opt-in proposal in [0046](0046-local-history.md). Extend [0003](0003-session-ownership.md) only for final text. Keep storage off until explicit consent. Capture a request identity and consent at recording start. Only confirmed insertion or a successful manual copy of pending text can redeem it once. Check consent again at redemption. Pause, clear and disable invalidate pending saves. Never record Practice, blocked, cancelled, discarded or still unconfirmed output.

Keep up to 100 phrases for one hour, one day by default, or one week. Expire from recording start. Shortening applies immediately and lengthening applies to future entries. Recheck on access, on wake and at launch. Pausing stops new saves and keeps expiry running. Turning off removes the archive. Clearing leaves the feature enabled. History copy is manual and never feeds history or Copy Last.

Use a single encrypted [archive](../../Sources/DictationKit/STATE.md#dictation-history) and in-memory search. Serialize writes off the main actor. Seal with AES-GCM and a local, non-synchronizing random key in the [macOS file-based Keychain](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains). The preview has no shared access group. Preserve unreadable files and fail closed until retry or explicit removal.

## Consequences

Delivery and Copy remain independent of storage errors. Older versions ignore the archive. No iCloud sync, audio, target metadata or search query is stored. Changing signing identity can require Keychain authorization. While the app is closed, expired ciphertext remains until the next successful cleanup. Removing history cannot erase clipboard contents or copies a user made elsewhere.
