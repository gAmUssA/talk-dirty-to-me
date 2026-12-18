---
# talk-dirty-to-me-lfuq
title: Keep first-run Qwen tokenizer diagnostics out of benchmark JSON
status: todo
type: bug
priority: normal
created_at: 2026-12-18T17:22:26Z
updated_at: 2026-12-18T17:22:26Z
---

Observed while checking the default-model control in talk-dirty-to-me-mre2. The first `DictationBench phrases qwen17 MANIFEST` with a new verified model folder writes a JSON measurement and an extra line containing the local tokenizer cache path to standard output. A strict JSON reader exits with a parse error. The next invocation with a verified tokenizer cache emits clean JSON with the same score.

The installed MLXAudioSTT Qwen3ASR tokenizer generator uses `print` when it creates its cache. Keep the dependency checkout untouched. GigaAM does not run that code.

- [ ] Reproduce in an isolated folder on the pinned MLX version and test both fresh and cached runs.
- [ ] Preserve diagnostics separately from the single structured result, including failure cases and the transcript-only command.
- [ ] Verify benchmark output contains no local paths, existing tokenizer checks remain intact and both Qwen choices work.
