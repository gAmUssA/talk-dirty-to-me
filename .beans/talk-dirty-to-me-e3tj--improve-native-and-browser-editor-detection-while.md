---
# talk-dirty-to-me-e3tj
title: Improve native and browser editor detection while preserving Copy
status: completed
type: bug
priority: high
created_at: 2026-12-14T16:00:15Z
updated_at: 2026-12-14T18:30:45Z
---

The live app recorded and transcribed successfully but repeatedly offered Copy in editable windows. Preserve safe fallback and avoid touching an unintended destination.

- [x] Reproduce or isolate the failed target checks and report the cause
- [x] Check Accessibility authorization and investigate native and browser controls
- [x] Record focus, privacy and delivery decisions and implement the fix
- [x] Test direct insertion, protected inputs, focus changes, clipboard restoration and Copy
- [x] Verify the rebuilt app and publish the updated preview when safe

The original detector uses only the application’s focused element and AXSelectedTextRange. A same-process AppKit probe inserted bilingual text into a text view, field, search field and combo box. It identified a password field. A read-only text view reported a caret just like an editor, with both text and value setters unavailable. In a local WKWebView the DOM focused every fixture but the application-level lookup returned AXError.failure. The command-line probe lacks cross-process consent, so these results do not identify the exact failure in the user’s installed app. Check permission inside that app and keep the reason with Copy.

ADR 0044 covers focused-window and system queries, Electron renderer exposure, capability checks, selection evidence, revalidation and direct write confirmation. The in-process AppKit service test replaced text and preserved an isolated clipboard. It caught moved selections, a different field, secure and read-only input, and a setter that accepted a request without inserting. The Chrome scratch fixture accepted bilingual replacement in plain and rich text and reloaded cleanly. That browser test uses the page’s own controls and does not establish a cross-app macOS permission grant. Check Editor reports the result for the signed app.

Verified a signed development build and the matching ad hoc source with 75 core tests, 32 native tests and 67 release checks. The signed preview and embedded runtime passed signature, extraction and mounted-image checks. A fresh launch still received an OS denial before editor detection. The cross-app consent check remains in c2hd.

## Summary of Changes

Shipped Check Editor, safer native and browser focus checks, and an access repair panel in [Preview 2](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.2). ADRs [0044](../docs/adr/0044-editor-focus.md) and [0045](../docs/adr/0045-typing-access.md) describe the boundaries. The PR and main builds passed. A public download matched the local SHA-256. Its mounted app matched the tested signed app. Apple Development signing is for preview use only. Actual consent and cross-app editor results remain in c2hd.
