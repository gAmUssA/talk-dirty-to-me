---
# talk-dirty-to-me-wlyi
title: Give the Finder disk image a branded drag-to-install view
status: completed
type: feature
priority: high
created_at: 2026-12-16T03:56:43Z
updated_at: 2026-12-16T04:30:05Z
---

All DMGs need a clear, high-resolution Finder background and real, aligned drag targets.

- [x] Design a bilingual, waveform-based layout using the existing brand.
- [x] Write Finder view settings during packaging without controlling the user’s Finder.
- [x] Verify the read-only volume, background, icon positions and Applications link.
- [x] Record the package contract, testing and build instructions.

A real Finder launch exposed a white window until the icon-view record included all three background color components. The corrected image opened at 768 × 544 with both icons at y=245, 1× and 2× art and a working Applications link. Twenty checks also exercise a stale alias, a missing color, shifted icons and damaged art.

## Summary of Changes

Added an original red waveform, English and Russian installation instructions, a direction arrow and the app volume icon. AppKit renders the two-resolution TIFF. Packaging writes icon placement and an image alias without automating Finder. Verified 20 installation checks and opened the real development-signed image in Finder. Its app matches Preview 8 byte for byte. See ADR 0061.
