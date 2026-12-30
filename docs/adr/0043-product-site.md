# 0043. Publish a static product site under gamov.io

## Status

superseded by 0085

## Date

2026-12-14

## Context

The product needs a short bilingual example and verified installation instructions. The main gamov.io site already uses GitHub Pages. A second root domain or an embedded live recognizer would add administration, bandwidth or microphone access.

## Decision

Publish only the app repository’s `site/` directory as a Pages project at `https://gamov.io/talk-dirty-to-me/`. Use relative assets and the existing account domain. Keep native models, audio and permissions in the Mac app. The page replays the three prepared welcome examples in the browser. The README shares the red waveform and download destination.

Use a locked Playwright Core dev dependency and the installed Chrome to verify small and large screens, reduced motion, keyboard operation, copy fallback and static links. Only main can deploy a passing site. The site has no runtime dependency, analytics or microphone path.

## Consequences

The root website and DNS remain independent. The page works without JavaScript for reading and installation. Treat the download name, test warning, cask name and version as one change when promoting a release. Keep the comparison tied to the published Hex documentation and model measurements.
