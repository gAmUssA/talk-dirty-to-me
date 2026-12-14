---
# talk-dirty-to-me-swau
title: Show how Talk Dirty to Me handles a bilingual Mac workflow
status: in-progress
type: task
priority: normal
created_at: 2026-12-14T17:19:16Z
updated_at: 2026-12-14T18:30:16Z
---

The old platform and feature checklist hides the reasons to pick this app.

- [x] Verify Hex capabilities and ground the comparison in app behavior and measurements
- [x] Show the workflow in the README and landing page
- [x] Capture useful follow-ups in the app plan, Beans and proposed ADRs
- [ ] Exercise accessibility, content, links and release downloads on the public site

Reviewed Hex v3.8.1 and dev b08040c23542. Its GigaAM v3 model entry targets Russian. Other Hex models handle multiple languages. Our 337 mixed readings from one speaker retained 1,794 of 2,093 marked English terms in Multilingual and 1,883 with the English hint, with 13 additional Russian-only word errors. Compare settings within this app. History talk-dirty-to-me-qxcj, optional iCloud talk-dirty-to-me-x9nk, explicit vocabulary talk-dirty-to-me-g2om, and profiles talk-dirty-to-me-k1k6 remain follow-ups.

- [x] Document a narrowly scoped quarantine command for a verified development preview
- [ ] Publish an Open Graph card and check the public image and metadata

The release notes, README and install panel use one SHA-256 check before a single-file xattr operation. Eight fixture cases in Bash and zsh covered a match, mismatch, missing file and absent attribute. Other attributes and adjacent files stayed intact. No system settings or actual downloaded application were changed. See ADR 0048. A static JPEG has matching Open Graph and large-card metadata. Chrome passed eight tests at ten widths, including keyboard copy and denied clipboard access. WebKit passed five sizes from 320 to 1440 pixels.

The pre-deploy build passed a read-only check of 16 links and 10 distinct HTTPS destinations. The public release, its checksum and all three copies of the test command agree. The product plan now includes GigaAM Multilingual v2, the three verified style results and the delivery checks. See the proposals in [ADR 0046](../docs/adr/0046-local-history.md) and [ADR 0047](../docs/adr/0047-icloud-sync.md). The public preview command follows [ADR 0048](../docs/adr/0048-preview-quarantine.md).
