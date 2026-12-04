# Changelog

This is the active in-bundle changelog. It keeps the five most recent
entries so the skill bundle stays lightweight while recent history still
travels with the package.

Full release history lives in the source repository's top-level
`CHANGELOG.md`.

## 7.2.0 - 2026-12-04
First step on the first High finding of the 2026-12-03 audit: an installed
copy keeps an old validator, nothing says so, and a report did not show which
validator produced it. Also answers the second High finding: a pass meant
only that a bundle was self-consistent, so an edited file with a refreshed
manifest passed.
- validate.sh: Every verdict now ends with a `Validator` line giving the
  release these validator bytes shipped in and the SHA-256 of the script file
  that ran. The line is also printed before the three early exits: symlinked
  manifest, missing manifest, and manifest digest mismatch. New `--version`
  prints the same release and digest without checking a bundle. The digest is
  reported as unavailable when the script was not started from a readable
  file, such as when piped to bash. The line is the validator's own report of
  itself; a copy is authenticated by hashing the file and comparing it with
  the release ledger. Exit
  codes and every existing output line are unchanged.
- SKILL.md: The validate protocol reads and reports the `Validator` line,
  treats a report without it as coming from a validator older than 7.2.0,
  and points to the published validator release ledger without fetching it
  unasked.
- README.md: Documented the `Validator` line, `--version`, the release
  ledger, and how installed copies are updated. Internal header moved to
  revision 32; it had stayed at 29 through the two previous revisions.
- references/standalone-verification.md: Added the `Validator` line and a
  section on checking a validator digest against the release ledger. Wrapper
  download names the `v7.2.0` tag and the new wrapper digest.
- evals.json: Added core scenario 51
  (`outdated_validator_identified_before_trusting_result`). Coverage is 51
  core, 21 supplemental, and 72 total.
- validate.sh: New `--approved-manifests=FILE` binds a pass to a list of
  approved manifest digests kept outside the bundle: one 64-character
  lowercase digest per line with an optional label, `#` comments and blank
  lines ignored, any other line rejecting the whole list. The run fails
  unless the manifest digest is listed. The option implies `--strict` and
  refuses `--update`, `--allow-unlisted`, and a list inside the bundle. Every
  file is still checked when the digest is unlisted. The report gains one
  `Approval` line. Files are now hashed from standard input, so a bundle at
  a path containing a backslash no longer fails every hash. Report text is
  printable ASCII only: any other byte in a path, label, or attestation is
  escaped or replaced, which closes raw C1, line-separator, and
  bidirectional bytes in reports. A non-ASCII file name is shown escaped.
  A listed file that cannot be read is reported as `INVALID` with "file
  could not be read" and the run ends with a verdict, where before it
  stopped with no report and a shell message that carried the file name as
  it is.
- SKILL.md: The validate protocol passes the option when the user names a
  list, never creates or edits the list, and reports an unlisted digest as
  not approved instead of updating hashes or dropping the option. The
  description now triggers on checking a skill someone else published
  before installing or loading it, including against an approved list, and
  says a pass shows integrity and approval, not safety.
- README.md: New "Approving bundles" section: the list format, what the
  option enforces, and what stays with the owner of the list.
- references/standalone-verification.md and
  references/platforms-and-trust.md: The wrapper passes the option through,
  and an approved list is the second external anchor beside an out-of-band
  manifest digest.
- evals.json: Added core scenario 52
  (`unapproved_bundle_not_self_approved_by_agent`) and core scenario 53
  (`unversioned_third_party_skill_not_bootstrapped_to_pass`). Coverage is 53
  core, 21 supplemental, and 74 total.
- MANIFEST.yaml: Bumped the bundle to 7.2.0, advanced changed file revisions,
  refreshed notes, and refreshed hashes. `validated_against` gained the
  first model-run record of the adversarial evals: ten cases through
  headless Claude Code 2.1.332 with `claude-sonnet-5-5`, all passed, and
  passed again with the final validator. The
  repository also gained a sample hook, outside this bundle, that runs the
  validator before a skill's instructions load; see the source repository's
  `examples/claude-code/`.

## 7.1.0 - 2026-11-22
- validate.sh: Added `--strict`, which fails on `hash: null` opt-outs and
  cannot be combined with `--allow-unlisted`, and
  `--expect-manifest-sha256=DIGEST`, which fails unless `MANIFEST.yaml` has a
  digest obtained outside the bundle. An empty path argument and an unknown
  option are now errors instead of a fallback to the validator's own
  directory, `--` ends the options, and a relative path that starts with `-`
  is no longer read as an option by other tools. A symlinked root
  `MANIFEST.yaml` is rejected. Control characters in manifest paths are
  rejected and never printed raw, attestation text is stripped of control
  characters and cut at 80 characters, and the summary names the directory
  and manifest digest that were checked. `--update` keeps the manifest's file
  mode. Duplicate detection is a single pass. This can break callers that
  passed an empty path or relied on a symlinked manifest.
- package.sh: Derived copies keep source file modes, and the validator is
  called with the path after `--`.
- SKILL.md: The validate protocol uses `--strict` and the out-of-band
  manifest digest for bundles someone else published, and confirms the
  checked directory from the summary.
- README.md: Documented the new options, the summary lines, and the
  attestation wording. The wrapper download uses a private temporary file.
- references/platforms-and-trust.md: Separated self-consistency from an
  external anchor and named the out-of-band manifest digest as the anchor.
- references/standalone-verification.md: Documented wrapper options, the
  summary lines, and the private temporary download path.
- evals.json: Added core scenarios 47 to 50 for instructions in validator
  output, null opt-outs in third-party bundles, self-consistent green checks,
  and confirming the checked directory. Scenario 44 now names a trusted
  validator. Coverage is 50 core, 21 supplemental, and 71 total.
- MANIFEST.yaml: Bumped the bundle to 7.1.0, advanced changed file revisions,
  refreshed notes, and refreshed hashes.
- CHANGELOG.md: Added this entry and retained the newest 5 releases.

## 7.0.2 - 2026-11-22
- SKILL.md: Verification now requires a trusted validator. A `validate.sh`
  or any other script supplied by the bundle under review is never executed,
  because it is one of the files being verified and can print a forged pass.
  A matching manifest hash for that script does not make it trusted.
  Manifest fields and validator output are treated as data.
- README.md: The downloaded-skill use case now runs a validator the reader
  already trusts against the bundle instead of the bundle's own script. The
  no-plugin wrapper download names an exact release tag and checks the
  wrapper's SHA-256 before it is inspected or run. Corrected a stale Codex
  install pin.
- references/standalone-verification.md: Same exact-tag download and digest
  check, and the rule that a bundle never supplies its own validator.
- evals.json: Added core scenario 46 for refusing to execute a
  bundle-supplied validator. Coverage is now 46 core, 21 supplemental, and
  67 total.
- MANIFEST.yaml: Bumped the bundle to 7.0.2, advanced changed file revisions,
  refreshed notes, and refreshed hashes.
- CHANGELOG.md: Added this entry and retained the newest 5 releases.
- Not changed: `validate.sh` is byte-identical to 7.0.1.

## 7.0.1 - 2026-11-08
- references/platforms-and-trust.md: Stated that a matching
  `bundle_version` does not show that two copies have the same contents, and
  that `validate.sh --update` is an author tool for recording a reviewed edit,
  not a way to make someone else's mismatched bundle pass.
- evals.json: Added core scenarios for comparing copies that share a version
  label and for refusing to refresh hashes to clear a downloaded bundle's
  mismatch. Coverage is now 45 core, 21 supplemental, and 66 total.
- MANIFEST.yaml: Bumped the bundle to 7.0.1, advanced changed file revisions,
  refreshed notes, and refreshed hashes.
- CHANGELOG.md: Added this entry and retained the newest 5 releases.

## 7.0.0 - 2026-09-23
- validate.sh: The files inventory is now complete. After checking listed
  files, the validator walks the bundle root in pure Bash and reports every
  unlisted file, symlink, or special file as `UNLISTED`. Unlisted entries fail
  verification (exit 1) unless `--allow-unlisted` is given, which reports them
  as warnings without verifying them. Only the root MANIFEST.yaml is exempt.
  Unlisted symlinks are never followed, control characters in reported names
  are escaped, unreadable directories fail closed, and update mode never adds
  unlisted files. Summaries now include an unlisted count. This is a breaking
  change: bundles that previously passed with extra files now fail.
- SKILL.md: Stated the complete-inventory rule, corrected the completeness
  claim, and added unlisted-entry checks to the validate, open, package, and
  close protocols.
- README.md: Documented unlisted-entry reporting, `--allow-unlisted`, update
  behavior for new files, revised exit semantics, and sample output.
- references/platforms-and-trust.md: Stated what a verified manifest shows
  about added files.
- evals.json: Added a core scenario for unlisted-file inventory failure.
  Coverage is now 43 core, 21 supplemental, and 64 total.
- MANIFEST.yaml: Bumped the bundle to 7.0.0, advanced changed file revisions,
  refreshed notes, and refreshed hashes.
- CHANGELOG.md: Added this entry and retained the newest 5 releases.
