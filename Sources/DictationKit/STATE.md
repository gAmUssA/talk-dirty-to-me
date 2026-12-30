# Local data contracts

The application stores configuration and model files. It keeps microphone samples, target fields and clipboard backups in process memory. Text stays in memory unless the user enables [History](#dictation-history) or exports a result. A manual copy exports the result to this Mac’s clipboard. Temporary paste uses a checked lease described in [ADR 0011](../../docs/adr/0011-clipboard-lease.md).

## Schema compatibility

[ADR 0018](../../docs/adr/0018-record-compatibility.md) covers the transition. Model locations use the numeric `schema_version` 2. Corpus manifests use 2 or 3. Preferences use revision 3 for earlier engines, revision 4 for GigaAM Multilingual v2, revision 5 for Copy Last, revision 6 for a saved vocabulary, revision 7 for saved profiles, revision 8 for a selected or saved GigaAM-Dev model, revision 9 for a nondefault microphone channel, revision 10 for a saved application assignment, revision 11 for a stored keyboard or Ukrainian choice and revision 12 for TinyASR in the current selection or any saved profile. The highest applicable revision wins. All keep `version` 1. Legacy records have `version` 1 and no schema marker. Reject any other revision or malformed required values. Only the owner writes an upgrade. Do not change a record in place when its revision is unknown.

### Preferences

`PreferenceStore` owns the `dictation.preferences` value in the app’s UserDefaults domain. Only the settings controller changes user settings. Loading a legacy record re-encodes its values. The revision 2 preference record and the original format both upgrade to revision 3 using automatic language detection. An absent record uses defaults. An invalid record disables changes until the user explicitly resets preferences.

For [stable releases](../../docs/adr/0059-stable-distribution.md), the domain is `io.gamov.TalkDirtyToMe`. An absent record permits one read of `dictation.preferences` from the preview domain `com.gamov.TalkDirtyToMe` per load. Save a validated copy in the stable domain. An existing stable value always takes priority. An unreadable record enters normal recovery and remains intact. Reset writes defaults in the active domain only.

[Sparkle](../../docs/adr/0060-signed-updates.md) owns its check interval, check dates, skipped versions and opt-in preference in the stable app’s defaults. The app does not parse, copy or migrate these third-party records. The signed Info.plist defines the channel and key. The model location, encrypted history archive and Keychain service retain their existing names.

The `preferences` object has these required keys except where marked optional.

| Key | Type or values | Default |
| --- | --- | --- |
| speech | gigaam, tinyasr, gigaam-dev, gigaam-dev-10k, qwen17, qwen06, parakeet, whisper, appleEnglish, appleRussian | qwen17 |
| languageOverride | optional english, russian or keyboard for GigaAM Multilingual v2, Qwen, TinyASR and Whisper. TinyASR and Whisper also support ukrainian | automatic |
| text | automatic, apple, qwen, none | automatic |
| style | verbatim, natural, clean | natural |
| shortcut | optionSpace, controlSpace, controlOptionSpace, commandShiftD, optionShiftD | optionSpace |
| copyLast | optional menuOnly, controlOptionC, optionShiftC or controlOptionCommandC | absent (off) |
| vocabulary | optional object with enabled and entries | absent (off) |
| profiles | optional array of named speech, language and style combinations | absent |
| appProfiles | optional object with enabled and a nonempty entries array of app assignments | absent |
| microphone | optional string containing an audio device UID | system default |
| microphoneChannels | optional nonempty map of nonempty Core Audio UIDs to one-based UInt32 channel numbers greater than 1 | channel 1 |
| fallbackToQwen, splitAtPauses, autoPaste | Boolean | true |
| holdToTalk, sounds, onboardingComplete | Boolean | false |

[Keyboard language](../../docs/adr/0081-keyboard-language.md) requires at least revision 11 for a `keyboard` or `ukrainian` override, including one retained behind a different model or in a profile. Reject those values in an older record. Switching to a model without that choice preserves the override for later and uses the model’s default. To downgrade, select Automatic on Whisper, then remove profiles that use either new choice. The other saved options determine the remaining revision.

At the start of a recording, read the primary language of the active macOS keyboard if the default or an enabled assignment could require it. Practice ignores assignments. Resolve the verified profile before mapping the language to a supported hint or Automatic. Manual recording changes expire at stop or cancellation. Never save input source IDs, the observed layout or a one-recording override. Ukrainian selected explicitly, by keyboard or by TinyASR detection uses Natural formatting with vocabulary in Clean mode when a text engine is enabled.

[TinyASR](../../docs/adr/0083-tinyasr-dictation.md) uses one language per recording. Only `automatic`, `keyboard`, `english`, `russian` or `ukrainian` may appear in a TinyASR profile. Detection never changes the stored choice. Before downgrading to revision 11, switch to another speech engine and remove or update every TinyASR profile. The next save uses the highest remaining revision.

The [GigaAM decoder](../../docs/adr/0037-static-gigaam-runtime.md) uses the [language choice](../../docs/adr/0021-language-choice.md) as an optional hint for Multilingual v2. Automatic means Multilingual without a hint. GigaAM preserves the stored `splitAtPauses` choice for other engines. Its [long-recording policy](../../docs/adr/0038-gigaam-long-recordings.md) is independent of this setting. Multilingual v2 requires at least revision 4.

[GigaAM-Dev](../../docs/adr/0067-gigaam-dev-models.md) uses `gigaam-dev` or `gigaam-dev-10k`. Each accepts only `automatic` in a profile and sends no hint to the decoder. Changing to either model preserves any stored language override for the next model that accepts it. A current or saved Dev selection requires revision 8. A download alone leaves preferences unchanged. Before returning to a build that predates Dev, select a different model and remove only profiles that name either Dev model.

[Copy Last](../../docs/adr/0053-copy-last.md) requires at least revision 5. Earlier records load with it disabled. With no profiles, saved spellings or Dev selection, disabling it restores revision 3 or 4. Switch away from Multilingual v2 as well for revision 3. The recent phrase, expiry and consent token exist only in memory. The token changes when the user clears the phrase or changes consent. Pending Copy is independent. Neither slot is serialized. A separate History opt-in allows the same final text to be saved independently.

[Vocabulary](../../docs/adr/0054-personal-vocabulary.md) requires at least revision 6. Older records have no list. The required `enabled` Boolean controls application. The `entries` array holds 1–64 explicit names. Each object has a required `spelling` and an optional `heardAs` string. Both fields use at most 6 words, 64 characters and 256 UTF-8 bytes. They require a letter and allow alphanumeric words with internal dots and hyphens and a trailing `++` or `#`. Saving normalizes Unicode and separates words with a single ASCII space. Reject invalid or repeated names and aliases on both input and decode, ignoring case and preserving accents. The lookup table is derived in memory. Its keys, unsaved drafts, test phrases and Practice samples are never serialized.

Adding, editing, pausing and removing entries use the same preferences writer. A paused list remains saved. Removing every entry removes the field and restores the revision for the remaining choices. Clear the list before downgrading to a version without vocabulary support.

[Profiles](../../docs/adr/0055-manual-dictation-profiles.md) require at least revision 7. Each of 1–8 entries requires a `name`, `speech`, `language` and `style`. Names use 1–32 characters and at most 128 UTF-8 bytes with a letter or number, single internal ASCII spaces, no controls or newlines and no case-insensitive duplicates. Speech and style use the values above. Language is automatic, keyboard, english, russian or ukrainian and must be supported by the chosen engine. A combination can have only one name. A current selection, menu state, readiness and application identities are never written into a profile. Older records have no profiles. Remove all profiles to return to the revision required by the other choices.

[App assignments](../../docs/adr/0079-application-profiles.md) require at least revision 10. Each of 1–32 entries contains a `bundleID` and a `profile` matching an existing profile name exactly. Bundle identifiers contain two or more dot-separated groups of ASCII letters, digits and hyphens, up to 255 bytes total. Reject duplicate identifiers ignoring case. Lookup uses an exact match. Both load and save reject dangling references. Keep all microphone channel and assignment validation at later revisions. No assignment is created on upgrade.

The first assignment enables automatic selection. Pausing it writes `enabled: false` and keeps the assignments. Manual profile selection also pauses it. Removing a profile removes all its assignments in the same save. Removing the final assignment omits the object and restores the revision required by the remaining settings. Only Settings writes these choices. The live editor, effective session settings, app paths and display names stay out of this table.

Before a downgrade remove features unsupported by the older version, starting with app assignments. Unknown revisions, inconsistent gates and malformed lists leave the original record unchanged.

Only the guide's explicit Finish or Skip Setup action sets `onboardingComplete` to true. It records tour completion independently of permission, drive or model readiness. Closing the window leaves the flag unchanged. Step navigation, the initial drive check, shortcut rehearsal and practice output are transient. See [ADR 0031](../../docs/adr/0031-first-run-guide.md), [ADR 0032](../../docs/adr/0032-practice-destination.md) and [ADR 0033](../../docs/adr/0033-first-volume-check.md).

Keep the record until reset or removal. Microphone and Accessibility consent, system model status and login item state always come from macOS.

[Check Input](../../docs/adr/0071-microphone-channels.md) saves only an explicit channel choice. A choice applies to the resolved device even when it is the system default. It survives disconnection. Choosing channel 1 removes that entry. Removing the last entry restores the earlier applicable revision. Check the actual channel count when the device opens and refuse a missing saved channel. Reset removes all choices. Older readers reject revision 9. Neither level readings nor device names are persisted.

### Last dictation report

The [report](../../docs/adr/0078-last-dictation-report.md) has no persisted record. It holds one set of classifications and timing in memory until the next real attempt, explicit clearing or quit. Protected transitions discard it. Copy Report exports only the displayed diagnostic facts and version header. Practice, Check Editor, History and Copy Last have independent lifetimes.

### Dictation history

`HistoryStore` owns `~/Library/Application Support/Talk Dirty to Me/History/archive` and its format. The path is independent of model settings. Only an explicit opt-in creates it. Absence means off for new installs and upgrades. A single app holds the writer lock. The private folder uses mode 0700, requests backup exclusion and contains the lock and an atomically replaced 0600 file. A separate non-synchronizing Keychain item supplies a 256-bit key. The archive holds the combined AES-GCM nonce, ciphertext and authentication tag of a binary property list. No plaintext index exists.

The root requires integer `schema_version` 1, `retention` (hour, day or week), Boolean `paused` and `entries`, newest first. Each entry requires integer `schema_version` 1, unique request UUID `id`, property-list dates `createdAt` and `expiresAt`, and `text` (nonblank, at most 16 KiB in UTF-8). Reject invalid dates, conflicting IDs and more than 100 entries. There is no previous format to migrate. An unreadable archive or unknown revision blocks reads and writes until retry with a compatible key and app, or explicit deletion. Only HistoryStore may migrate future revisions. Older previews ignore this file and cannot expire its contents.

The coordinator grants each non-Practice recording one opportunity to save while enabled and unpaused. Confirmation or successful manual copy submits the final text and request ID. Pause, clear and disable revoke outstanding consent. Check expiry before display and copy, on reload and while running. Entries expire at the earlier of the saved deadline and the current retention limit from recording start. A backwards clock never exposes a future entry. Delete removes the selected record. Clear All removes all entries while preserving retention and pause. Turn Off deletes the archive and removes its key. None of these actions changes Copy Last, pending Copy or the clipboard. See [ADR 0058](../../docs/adr/0058-encrypted-dictation-history.md).

### Model location

`ModelLocation` owns `~/Library/Application Support/Talk Dirty to Me/storage.json`. Its `path` is a standardized absolute local directory other than the filesystem root. Both the app picker and `model-tool location` select through this writer. They require an existing writable folder. A legacy read upgrades the record atomically even if the volume is offline. All readers check actual directory access. A missing record selects the application support Models folder. An explicit selection lasts until changed. Selection leaves existing weights in place.

### TinyASR pack

[The bundled catalog](../../docs/adr/0082-tinyasr-distribution.md) maps `tinyasr` to one revision directory. The three local files are `en-ru-uk.tzf.gz`, `silero_vad.onnx.gz` and `tinylid.bin.gz`. Only remote URLs include the `models/` prefix. Storage and resume count compressed bytes. Each cold load checks the archived bytes against the bundled digests before expanding one gzip member per file to an exact memory size. No expanded model is written. Removing this model leaves every other model in place.

### Partial downloads

[ModelManager](../../docs/adr/0072-resumable-model-downloads.md) owns hidden staging under the selected root. The directory name is the record. Its fields are `.tdtm-partial-schema_version-1-MODEL-LOCATION-ASSETS`. MODEL is the exact catalog ID. LOCATION is the lowercase SHA-256 of the volume UUID string, a slash and the root directory inode in decimal. ASSETS is the lowercase SHA-256 of the ordered asset lines joined by a newline. Each line contains the pinned URL, decimal length and lowercase digest separated by single spaces. Both hashes use UTF-8.

There is no saved offset, credential, redirect URL or resume blob. Only regular, singly linked catalog files belong in the directory. Recheck their lengths from disk on every attempt. The app also checks the directory inode from its inventory before resuming or discarding. Ignore other schema versions, location keys and legacy random staging names. Report unsafe entries without resuming or discarding them. Independent, validated downloads remain available. A different asset digest on this volume identifies an older download available for discard. An explicit install in the app or model tool can resume the current identity. Cancellation and failure keep valid partial bytes until installation or confirmed discard. No installed model is overwritten.

### Benchmark corpus

`Corpus` owns and validates manifests for `Fixtures`, `NoiseFixtures`, `Measure` and `DeliveryProbe`. Use `schema_version` 3 exactly when one or more samples have the Ukrainian language code `uk`. Otherwise write revision 2 and accept revision 2 or legacy manifests. The readers never modify supplied recordings or manifests. `synthetic` is a required Boolean. `samples` is a nonempty array with unique local filenames. Each sample needs `file`, `language` (`en`, `ru`, `uk` or `mixed`), `reference` and `switched` (an array of exact reference phrases). Mixed samples require both scripts and at least one switched term. Reject traversal and symbolic links. Keep the corpus outside the checkout until its owner deletes it.

The `noise` command writes new `filtered` and `hum` folders under a fresh destination. Each has the same corpus schema, source `synthetic` flag, sample order, language, references and marked terms. Numbered 16 kHz mono CAF files contain the mixed audio. The caller owns these copies and their deletion. They can contain personal recordings and text.

The `delivery` command writes a separate JSON report to standard output. Version 1 requires `schema_version`, `engine`, `synthetic`, `fieldSwitchBlocked` and positive `attempts`. The counts `confirmed`, `missed`, `duplicate`, `wrongTarget` and `unconfirmed` sum to `attempts`. A failed field-switch control aborts the run. `recognition` covers all attempts. `insertion` and `releaseToConfirmation` cover confirmed attempts only and are absent when none succeeded. Each distribution has a count and minimum, median, p95 and maximum in milliseconds. Keep only aggregates. Consumers should reject unknown versions. The app never reads this output.

## Other data

- `ModelCatalog` owns the bundled, developer-authored `Models.json` version 1. Each source pins an engine, repository, full revision and a list of names, byte counts and SHA-256 hashes. Each GigaAM ID requires exactly one GGUF. The two Dev models share a source revision and use separate ID-prefixed directories. The static decoder checks the variant after verification. Multilingual v2 requires the multilingual v2 variant and the Dev models require bilingual v4. MLX entries require configuration and safetensors and reject GGUF. `ModelManager` alone installs and trashes revision directories. Only explicit installation performs network downloads. Verify the selected revision before loading. The pinned MLX Audio loader creates its own Qwen tokenizer cache from verified files. [ADR 0020](../../docs/adr/0020-tokenizer-digest.md) defines its validation.
- `Measure` prints a summary with `schema_version` 2. `engine` and `operation` are required. `textEngine` identifies a selected editor. `synthetic` records provenance. `warmupMS` measures preparation and one run. `warm` and optional `accepted` contain count, minimum, median, p95 and maximum in milliseconds. `peakMLXBytes` counts MLX allocations. `processors`, `outcomes` and `fallbackCount` distinguish unchanged, approved, declined and fallback results. The version 1 benchmark lacked `outcomes` and pooled approvals with declines. `groups` maps language codes, including `uk`, to clips, words, edits, switched and retained. These reports contain aggregate values. The benchmark never stores them unless its caller redirects output.
- SwiftPM owns the format of [Package.resolved](https://docs.swift.org/swiftpm/documentation/packagemanagerdocs/resolvingpackageversions/). XcodeGen regenerates the project from `project.yml`. Preserve the exact resolved graph in `Dependencies.resolved` for clean builds.
- Beans owns the tracker under `.beans` and its project configuration. Use the [Beans CLI](https://github.com/hmans/beans) for updates. Run `beans prime` for the local workflow.
