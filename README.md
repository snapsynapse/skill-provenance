[![Validate bundle](https://github.com/snapsynapse/skill-provenance/actions/workflows/validate.yml/badge.svg)](https://github.com/snapsynapse/skill-provenance/actions/workflows/validate.yml) [![Project Status: Active – The project has reached a stable, usable state and is being actively developed.](https://www.repostatus.org/badges/latest/active.svg)](https://www.repostatus.org/#active)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://github.com/snapsynapse/skill-provenance/blob/main/LICENSE)
[![Stable bundle](https://img.shields.io/github/v/tag/snapsynapse/skill-provenance?filter=v%2A&label=bundle)](https://github.com/snapsynapse/skill-provenance/releases/tag/v7.2.0)
[![GitHub Marketplace](https://img.shields.io/badge/GitHub%20Marketplace-Skill%20Provenance%20Validate-blue)](https://github.com/marketplace/actions/skill-provenance-validate)

# Skill Provenance

Find out whether a skill bundle still matches the files recorded in its
manifest.

A copied skill can keep the same filename and version label after its
instructions change. Skill Provenance checks the bundle against its recorded
SHA-256 hashes and names the files that no longer match.

## See it catch a changed file

This trial checks a disposable copy of this repository's own bundle. It needs
Git, Bash, awk, and `shasum` or `sha256sum`. It installs no plugin or skill,
calls no model, and never runs the target `SKILL.md`; the only code it runs is
the validator. The clone is the only network step: because `verify.sh` sits
beside the canonical `skill-provenance/validate.sh` in the checkout, it checks
that validator against its pinned SHA-256 and runs it locally.

Get the exact v7.2.0 release, copy its bundle to a temporary directory, and
check the copy:

Literal
```bash
git clone --quiet https://github.com/snapsynapse/skill-provenance.git
cd skill-provenance
git -c advice.detachedHead=false checkout --quiet v7.2.0
SP_TRIAL="$(mktemp -d "${TMPDIR:-/tmp}/skill-provenance-trial.XXXXXX")"
cp -R skill-provenance "$SP_TRIAL/bundle"
bash ./verify.sh "$SP_TRIAL/bundle"; echo "exit $?"
```

Every file matches. The output ends with:

```text
Validator 7.2.0 sha256:d71a95829c68cda1191887ca704ca9cb9b57e9a20adc0ed6508ee530f110c139
Checked 11 files, skipped 0, unlisted 0, errors 0
All hashes verified.
exit 0
```

The `Validator` line names the release and SHA-256 of the validator that ran.
Through `verify.sh` it always equals the wrapper's pin.

Now change the copy's instructions and leave its manifest and version label
alone:

Literal
```bash
printf '\n<!-- Changed after the recorded manifest. -->\n' >> "$SP_TRIAL/bundle/SKILL.md"
bash ./verify.sh "$SP_TRIAL/bundle"; echo "exit $?"
```

The output starts and ends with:

```text
MISMATCH SKILL.md
  expected: f1e7063c09e04b3424971fcf35b1aa7f12266a1d94c888d4f5383a2a1af9b430
  actual:   41abb9bd0017e271c83b5475dffd0c18e40bdacf8bb15beb23fa5e4123ae90d3
OK       README.md
...
Checked 11 files, skipped 0, unlisted 0, errors 1
exit 1
```

The copy still says `bundle_version: 7.2.0`, and its `MANIFEST.yaml` is
byte-identical to the released one. The validator still names `SKILL.md` as
the file that no longer matches. Exit 1 is the detection result the trial is
meant to show. A fresh copy from the same checkout returns to exit 0.

This compares files with the supplied manifest. It does not establish who
published the bundle, that the skill is safe, or that the manifest itself
deserves trust. A publisher who changes both a file and the manifest can make
them match again. See [Trust and integrity](#trust-and-integrity), and
[Require approval, not only consistency](#require-approval-not-only-consistency)
for a check that a refreshed manifest does not pass.

Remove the trial directory when finished:

Literal
```bash
rm -rf -- "${SP_TRIAL:?}"
```

## Check a bundle you already have

From the same checkout, point the wrapper at a directory that holds a
`SKILL.md` and `MANIFEST.yaml`. Verification reads the target and does not
change it.

Replace: TARGET_SKILL_DIRECTORY -> the directory containing the reviewed `SKILL.md` and `MANIFEST.yaml`

Customize
```bash
bash ./verify.sh "TARGET_SKILL_DIRECTORY"; echo "exit $?"
```

Without a checkout, the standalone wrapper under [Quick install](#quick-install)
works the same way, except that it downloads the canonical validator at run
time and refuses to run it unless it matches the pinned SHA-256. See
[standalone verification](skill-provenance/references/standalone-verification.md).

| Result | What it establishes | Next action |
|---|---|---|
| Exit 0 | Every listed file matched its recorded hash and nothing unlisted was present. Files the manifest explicitly opts out of hashing stay unverified. | Read the checked, skipped, and unlisted counts. Assess source and behavior separately. |
| Exit 1 with `MISMATCH` | A named file differs from its recorded digest. | Compare the change against a trusted reference before accepting it or recording it as a new version. |
| Exit 1 with other findings | For example a missing file, an `UNLISTED` file, an unsafe path, or a validator that did not match the wrapper's pin. | Read the specific finding. Not every exit 1 means changed instructions. |
| Exit 2 | The target has no `MANIFEST.yaml`, so there is no recorded state to compare. | Get the intended baseline from its publisher, or review the [bootstrap prompt](skill-provenance/references/standalone-verification.md#bootstrap-without-installing-the-plugin) as a separate choice. Bootstrapping records current contents; it does not prove them. |

Version labels identify a release; digests detect changed content. A matching
hash does not show that the labeled version is the newest, that the source is
genuine, or that the skill is safe. `ATTEST` lines report which agent last
validated the bundle; they are informational and never change the integrity
verdict.

Use Skill Provenance in a project? Submit a
[compatibility or adoption report](https://github.com/snapsynapse/skill-provenance/issues/new?template=compatibility-report.yml).
Reports are classified under the repository's
[adoption evidence contract](docs/adoption-evidence.md), so public listings
and download counts are not overstated as verified use.

## Who this is for

Teams that build, distribute, or run Agent Skills across multiple surfaces and need to know a bundle is the version they trust and hasn't silently drifted.

## What problem it solves

Skill Provenance provides portable provenance, integrity, and drift control
for Agent Skills across local folders, registries, platform uploads, and
multi-agent sessions.

Agent Skills move across local folders, registries, and platform uploads with no portable way to verify version, integrity, or drift. Skill Provenance makes a bundle's identity and integrity travel with it.

Governing skill-driven work starts with knowing what ran. Skill Provenance
shows which version of a skill was reviewed, which is deployed, and whether
they still match, without claiming the skill is safe.

In a public registry-diff history recomputed here and confirmed by its
observer on 2026-09-13, 66 of 1,210 Agent Skill instruction-text changes, or
5.5 percent, had no version movement. This is a dated observation, not a live
metric. An earlier reported 14.2 percent could not be reproduced and should not
be cited. A version label alone does not show whether the bytes changed, which
is why the digest is load-bearing while semver remains a useful release label.
See the [evidence note](docs/state-of-skill-versioning-2026.md).

## Canonical URL

https://skillprovenance.dev/

Citation metadata is available in [CITATION.cff](CITATION.cff). Release
artifact classes and their verification boundaries are documented in
[release provenance](docs/release-provenance.md).

```
Before                              After
------                              -----
SKILL_v4.md                         SKILL.md          (version lives inside)
SKILL_v5.md                         MANIFEST.yaml     (what's in the bundle)
evals_old.json                      CHANGELOG.md      (what changed and why)
evals.json
"which one is current?"             "bundle is at 4.8.0, evals are stale"
```

Agent Skills move between sessions, surfaces, and platforms. Every
boundary crossing is a chance for version confusion, silent drift, or
modified bundle contents that no one can verify. Skill Provenance keeps
version identity, staleness detection, and hash-based integrity
verification *inside the bundle* so it survives every transition.

**For authors:** Know what version you're working on, what's stale, and
what changed — across Chat, Code, Cowork, API, and non-Claude platforms.

**For teams:** Know which copy is current when the same skill is installed
in five places across three platforms.

**For trust:** Verify that a downloaded or shared bundle matches its
recorded state before installing it. SHA-256 hashes in the manifest
catch tampering and accidental drift alike.

## Why this still exists

Most ecosystem tools track source, registry, install, or deployment state.
Skill Provenance tracks the actual multi-file bundle an agent is editing.
That matters when `SKILL.md`, evals, scripts, packages, and deployed
copies can drift independently.

It is the author-side layer that complements package managers, registries,
and platform APIs:

| Approach | Tracks versions | Detects staleness | Cross-session | Cross-platform | Integrity |
|---|---|---|---|---|---|
| **GitHub `gh skill`** | Source/ref/tree | No | Repo-bound | Partial | Source pinning |
| **ClawHub / registries** | Registry versions | No | Consumer package | Partial | Install trust |
| **Claude Skills API** (`/v1/skills`) | Platform versions | No | Single surface | No | Deployment record |
| **Filename suffixes** (`_v5`) | Poorly | No | No | No | No |
| **Skillman** | Pins versions | No | Consumer-side only | No | No |
| **Skill Provenance** | Yes (semver) | Yes | Yes (manifest travels) | Yes | Yes (SHA-256) |


## Quick install

Before installing from a public source, use the GuideCheck assistant
guide to verify the bundle fetch and manifest integrity:
[https://skillprovenance.dev/.well-known/assistant-guide.txt](https://skillprovenance.dev/.well-known/assistant-guide.txt).
The guide is a bounded, human-verifiable instruction surface; it checks
the bundle before install, but does not install anything for you.

**GitHub CLI (Codex and other supported agents):**

Preview the current stable v7.2.0 release before installing it.

Literal
```shell
gh skill preview snapsynapse/skill-provenance skill-provenance@v7.2.0
gh skill install snapsynapse/skill-provenance skill-provenance@v7.2.0 --agent codex --scope user
```

This repository publishes two release tag families. Bundle releases use
`vX.Y.Z`; GuideCheck assistant-guide releases use `guidecheck-X.Y.Z`. Use an
exact bundle tag for Agent Skill installs, the validation action, and the
`.skill` archive. A provider's generic latest label can select the other tag
family.

The repository also contains `.codex-plugin/plugin.json` for Codex plugin
packaging. Its presence does not imply that a public plugin listing exists.

**No plugin required:**

Download the standalone wrapper from its immutable release tag, check its
SHA-256, and inspect it. Stop if the second command does not print `OK`. Use
`sha256sum -c` where `shasum` is absent. The wrapper then verifies the
canonical validator against a pinned SHA-256 before running it.

Literal
```shell
SP_VERIFY="$(mktemp "${TMPDIR:-/tmp}/skill-provenance-verify.XXXXXX")"
curl -fsSLo "$SP_VERIFY" https://raw.githubusercontent.com/snapsynapse/skill-provenance/refs/tags/v7.2.0/verify.sh
echo "160700e30134ffdef800235a95e52b2c26281d294111fd88e0d6fed9f62bf620  $SP_VERIFY" | shasum -a 256 -c
sed -n '1,220p' "$SP_VERIFY"
```

Run the next block in the same shell session, so `SP_VERIFY` is still set.
`--strict` fails on `hash: null` opt-outs, which is what you want for a
bundle someone else published. Drop it for your own bundle if that bundle
uses an intentional opt-out.

Replace: TARGET_SKILL_DIRECTORY -> the local directory containing `SKILL.md` and `MANIFEST.yaml`

Customize
```shell
bash "$SP_VERIFY" --strict TARGET_SKILL_DIRECTORY
```

For an unversioned bundle, use the portable prompt in
[`skill-provenance/references/standalone-verification.md`](skill-provenance/references/standalone-verification.md).

**Claude Code (Plugin):**
```shell
/plugin marketplace add snapsynapse/skill-provenance
/plugin install skill-provenance@snapsynapse-skill-provenance
```

After install, five commands are available:
- `/skill-provenance:open` — verify bundle integrity at session start
- `/skill-provenance:validate` — run the hash/inventory check only
- `/skill-provenance:close` — update versions, hashes, changelog when done
- `/skill-provenance:handoff` — generate a handoff note for the next session
- `/skill-provenance:bootstrap` — add version tracking to an unversioned bundle

A plugin from a third-party marketplace does not update itself unless
auto-update is turned on for that marketplace. See
[Keep an installed copy current](#keep-an-installed-copy-current).

**Claude (Settings UI):**
Download `skill-provenance.skill` from the [stable v7.2.0 bundle release](https://github.com/snapsynapse/skill-provenance/releases/tag/v7.2.0) and install:
`claude.ai` -> Profile icon -> `Settings` -> `Skills` -> `Add Skill` -> select the file.

If your loader only accepts `.zip` or `.md` uploads, rename
`skill-provenance.skill` to `skill-provenance.zip` before uploading. This
is the tested path for Perplexity Computer. The archive contents stay the
same.

**Claude Code / Codex / Gemini CLI (manual):**
Use the canonical [`skill-provenance/`](skill-provenance/) directory for
Claude-compatible tools. For Codex, Gemini CLI, or other strict loaders,
generate a derived minimal-frontmatter copy with
`./skill-provenance/package.sh strict`, which writes to
`build/strict/skill-provenance/` by default.

Some cross-client tooling also recognizes `.agents/skills/`. The same
directory bundle can be placed there when you want a neutral install path.

**ClawHub:**
`openclaw skills install @snapsynapse/skill-provenance`

**[GitHub Actions Marketplace](https://github.com/marketplace/actions/skill-provenance-validate):**
```yaml
steps:
  - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4.4.0
  - id: provenance
    uses: snapsynapse/skill-provenance@v7.2.0
    with:
      bundle-path: skill-provenance
      strict: true
  - run: echo "Checked manifest ${{ steps.provenance.outputs.manifest-sha256 }}"
```

`strict: true` fails on `hash: null` opt-outs. `expected-manifest-sha256`
takes a digest you recorded outside the bundle and fails the run when the
manifest differs. A green check without it means the files agree with the
manifest in the same commit, which a pull request can change together. Pin
third-party actions to a commit, as the checkout line shows; a release tag
of this action is immutable, and a commit SHA is stricter still.

`approved-manifests` closes that gap. The run fails unless the manifest
digest is in a list of approved digests, and on a pull request the list is
read from the base branch, never from the pull request. See
[Require approval, not only consistency](#require-approval-not-only-consistency).

Then tell the agent:
> "Use the skill-provenance skill to bootstrap this bundle."

### Keep an installed copy current

An installed copy keeps the validator it was installed with until you
update it. This project makes no network calls, so checking for a newer
release and updating are steps you take.

From 7.2.0 every validator report ends with a `Validator` line, and
`validate.sh --version` prints the same release and SHA-256. A report without
that line, or a validator that rejects `--version`, is older than 7.2.0. The
release ledger at
[`validator-releases.txt`](https://skillprovenance.dev/validator-releases.txt)
lists every released validator digest as `current`, `superseded`, or
`unsupported`. [SECURITY.md](SECURITY.md#security-fixes-by-release) says what
each release fixed.

**Claude Code plugin.** Third-party marketplaces have auto-update off by
default. Turn it on with `/plugin`, the Marketplaces tab, and
`snapsynapse-skill-provenance`, or update by hand from a shell and then
restart Claude Code or run `/reload-plugins`:

Literal
```shell
claude plugin marketplace update snapsynapse-skill-provenance
```

Literal
```shell
claude plugin update skill-provenance@snapsynapse-skill-provenance
```

**Other surfaces.** Replace an uploaded `.skill` archive with the one from
the newest bundle release. Rerun `gh skill install` with the new tag.
Download the standalone wrapper again from the new tag: a wrapper you already
have stays pinned to its release's validator. Move a workflow's
`snapsynapse/skill-provenance@` reference to the new tag or commit.

### Require approval, not only consistency

A passing check shows that a bundle's files agree with the manifest beside
them. Anyone who can change the files can change the manifest in the same
commit, and the check still passes. To make a pass mean "someone approved
this exact bundle", keep a list of approved manifest digests outside the
bundle and bind the check to it.

The list is a text file. Each line is the SHA-256 of an approved
`MANIFEST.yaml`, then an optional label. Blank lines and lines that start
with `#` are ignored, and a line of any other shape rejects the whole list.
The output of `shasum -a 256` is already a valid line:

Customize

Replace: PATH_TO_BUNDLE -> the directory that holds the skill's `MANIFEST.yaml`
```shell
shasum -a 256 PATH_TO_BUNDLE/MANIFEST.yaml >> approved-manifests.txt
```

From a shell, pass the list to a validator you trust. The option is always
strict, refuses `--update`, and refuses a list that sits inside the bundle:

Customize

Replace: PATH_TO_BUNDLE -> the directory that holds the skill's `MANIFEST.yaml`
```shell
./skill-provenance/validate.sh --approved-manifests=approved-manifests.txt -- PATH_TO_BUNDLE
```

In a workflow, give the action the path of the list in your repository:

Customize

Replace: skills/my-skill -> the bundle directory in your repository
```yaml
on:
  pull_request:
  push:
    branches: [main]
permissions:
  contents: read
jobs:
  approved-skill:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262 # v4.4.0
      - uses: snapsynapse/skill-provenance@v7.2.0
        with:
          bundle-path: skills/my-skill
          approved-manifests: approved-manifests.txt
```

On a pull request the action looks up the tip of the base branch and reads
the list from that commit, so a pull request that edits a skill, refreshes
its manifest, and adds the new digest to its own copy of the list still
fails. The branch is read from the repository the runner names in
`GITHUB_SERVER_URL` and `GITHUB_REPOSITORY`, not from the remote called
`origin`, which a checkout can point at the pull request's fork. On other
events the action reads the checked-out file. Use one job per bundle, or a
matrix, when a repository holds several skills.

How a change gets approved:

1. The author opens a pull request. The check fails with `Approval NOT
   LISTED` and prints the new manifest digest. Every file is still verified,
   so the reviewer can see that the bundle is consistent.
2. Someone allowed to change the list reviews the pull request and adds that
   digest to the list on the base branch.
3. The author re-runs the check. It reads the base branch again and passes.
4. After the merge, remove the digest of the version that was replaced, so
   that only the current version is approved.

The list is the approval, so the control that matters is who can change it.
Give it an owner in `CODEOWNERS`, with the workflow directory, and require
code owner review on the branch:

Customize

Replace: @your-org/skill-approvers -> the team or user that approves skills
```text
/approved-manifests.txt @your-org/skill-approvers
/.github/ @your-org/skill-approvers
```

Set it up so that the approval holds:

- Make the check required, and put the workflow that runs it under the same
  control as the list: protect `.github/` as above, or run the check from an
  organization ruleset's required workflow.
- Keep a list on every branch you protect. A pull request is judged by the
  list on its base branch.
- Run the check on `pull_request` and on `push` to protected branches, as
  the example does.
- In a job that runs only on pull requests, set
  `approved-manifests-source: base-branch`. An empty list path is then an
  error. With `auto`, the approval check runs when `approved-manifests` is
  set.
- The base branch is fetched with the checkout's credentials. On a private
  repository checked out with `persist-credentials: false`, the fetch fails
  and so does the run.
- Read the verdict from the exit status and from the one line that starts
  with `Approval `.
- To keep the list in a separate policy repository, check that repository
  out in an earlier step and set `approved-manifests-source: file`. Use
  `file` only for a list the pull request cannot change.
- The list is an allowlist of manifest digests. It records which bundles
  were approved. It is not a package-manager lockfile and not a review of
  what a skill does.

### Enforce the check before a skill loads

Everything above is a check someone has to run. An agent that is told to
verify a skill can skip it, and a harness loads a skill's instructions
before the agent has read any advice about verifying them.

[`examples/claude-code/`](examples/claude-code/) is a sample that closes
that gap for Claude Code. A hook runs before a skill's instructions load,
both when the model asks for the skill and when a person types `/name`, and
blocks the load unless the skill verifies against your approved list. It
ships with settings samples for one user and for managed, organization-wide
settings, and with its own regression tests.

It is a sample with a defined scope. To enforce the check, install it
through managed settings. [The sample's README](examples/claude-code/README.md)
gives the setup, what the hook checks, what was observed about Claude Code
and on which version, and how the sample was tested.


## What it does

**When you open a session**, it reads the manifest, checks that all files are present, verifies hashes, flags anything stale, and tells you what needs attention.

**When you close a session**, it updates internal version headers where applicable, recomputes manifest hashes, appends to the changelog, and flags any files that should have been updated but weren't.

**When you hand off between sessions**, it can generate a handoff note with current state, accomplishments, stale files, and next steps when you're crossing a stateless boundary like Chat. In filesystem-native workflows, the manifest and changelog are usually enough.

**When you need a commit message**, it can produce one inline by default, with a `git_commit.txt` file only when you explicitly want that convenience.

**When you have deployed copies**, it can record optional deployment metadata in the manifest so API uploads, settings installs, and local directory copies can be traced without replacing platform-native version systems.

**When you only need validation**, it runs the local hash and inventory
check without doing the broader open-session review or changing files.


## Platform support

| Platform | Status | Frontmatter | Notes |
|---|---|---|---|
| **Claude** (Chat, Code, Cowork) | Pass | `name` + `description`, or with `metadata` block | Full support. Settings UI imports/exports `.skill` ZIP. |
| **Claude API** | Compatible | `name` + `description` + `metadata` | Skills uploaded via `/v1/skills` with epoch-timestamp versioning. Manifest maps to API versions. |
| **Claude Agent SDK** | Compatible | Same as Claude Code | Filesystem-based. Skills loaded via `setting_sources` config. |
| **Codex** (OpenAI) | Pass | `name` + `description` only | Extra frontmatter fields rejected. |
| **Gemini CLI** (Google) | Pass | `name` + `description` only | Skill loading, bootstrap, and Gems workflow validated. |
| **Perplexity Computer** | Pass | `name` + `description` only | Tested with `.zip` upload flow. Trigger-rich descriptions help discovery; `.skill` must be renamed to `.zip`. |
| **GitHub Copilot / VS Code** | Compatible | Follows agentskills.io spec | Skills in `.github/skills/`. |
| **Cursor** | Compatible | Follows agentskills.io spec | Skills in `.cursor/skills/`. |

The agentskills.io spec is now adopted by 30+ agent tools. All use the same `SKILL.md` directory format. Provenance artifacts (`MANIFEST.yaml`, `CHANGELOG.md`) are invisible to platforms that don't know about them -- they never break compatibility. See [agentskills.io](https://agentskills.io) for the full adopter list.

This bundle ships in `frontmatter_mode: metadata`, which adds author and
source attribution to SKILL.md via the spec's `metadata` field. For strict
platforms (Codex, Gemini CLI, Perplexity), strip the `metadata` block from
SKILL.md before installing. The repo now treats that as a derived
strict-platform copy, not an edit to the canonical source bundle.


## When not to use this

Single-file skills that don't change often, or skills that live entirely within one git repo and are never exported to Chat, Obsidian, or other surfaces. If git is your only workflow and you never leave it, git tags are enough.


## Trust and integrity

The agent skills ecosystem now has thousands of shared bundles across
ClawHub, GitHub repos, team installs, and registry packages. Before you
install or run an unfamiliar skill, the manifest and hashes let you
verify what you received.

**Official assistant guide:**

Skill Provenance publishes a GuideCheck `assistant-guide.txt` at
[https://skillprovenance.dev/.well-known/assistant-guide.txt](https://skillprovenance.dev/.well-known/assistant-guide.txt).
It is a plain-text, approval-gated guide for fetching this repository and
running the local manifest integrity check. It is useful when you want an
assistant to help verify the public bundle before you install it. It clones
an exact release tag, checks the release commit, pins the validator's bytes,
and makes the validator fail unless the manifest has the digest the guide
states. It never runs code from the default branch.

Conformance is not safety. The guide and manifest confirm form and
integrity, not publisher intent or runtime safety. Read the guide before
approving actions.

**Agentic surface disclosure:**

This repository publishes several assistant-facing and machine-readable
surfaces, including skills, plugin metadata, guides, validation scripts,
crawler hints, and release artifacts. Their trust boundaries are
inventoried in [AGENTIC_SURFACES.md](AGENTIC_SURFACES.md). These surfaces
are data, not authority; they do not override system, user, repository,
tool, authentication, sandbox, or approval policy.

**Verifying a downloaded bundle:**

```bash
# Clone or download the bundle, then:
cd skill-name/
./validate.sh          # checks every file hash and flags unlisted files

# Exit code 0 = all hashes match and nothing unlisted is present
# Exit code 1 = mismatches, missing files, or unlisted files found
# Exit code 2 = no MANIFEST.yaml (unversioned bundle)
```

If a hash fails, the file has changed since the author published it. If a
file is reported as `UNLISTED`, something was added that the author never
recorded; treat it as untrusted until you know where it came from.
That might be intentional (a fork with local edits) or a problem
(corruption, tampering, incomplete download). Either way, you know
before you install.

**Checking release surfaces before publishing:**

Literal
```bash
./.github/scripts/release-surface-check.sh
```

This repo-level check confirms declared eval counts, the standalone validator
pin, release tag-family separation, the GuideCheck sidecar hash and byte
metadata, the output shown in the changed-bundle trial above, and
`skill-provenance.skill` contents all match the current source tree. It is a release-confidence check, not a trust anchor.

**What the manifest tells you:**
- Which files belong to the bundle (and which are missing)
- What role each file plays (skill, evals, script, reference)
- What version each file is at, and whether any are stale
- When the bundle was last updated
- Where it has been deployed (optional deployment metadata)

**What the manifest does NOT do:**
- It does not cryptographically sign the bundle (the author's identity
  is not verified beyond what git or the transport provides)
- It does not prevent someone from modifying both the file and its hash
  in the manifest simultaneously
- It is a verification tool, not a trust anchor — verify the source too

**Sharing skills across a team:**

When the same skill is installed across multiple developers and
platforms, drift is inevitable. One person updates their local copy,
another deploys an older version to the API, a third installs from
ClawHub. The manifest's deployment metadata and per-file versioning
make the answer to "which copy is current?" unambiguous:

```bash
# Check your local copy
./validate.sh

# Compare bundle_version in your MANIFEST.yaml against:
# - The API deployment timestamp in deployments.api
# - The ClawHub published version in deployments.clawhub
# - Your colleague's bundle_version
```

The changelog tells you what changed between versions. The manifest
tells you whether a specific copy matches. Together they answer both
"what happened?" and "is this the right one?"


## What's in this repo

```
.github/workflows/validate.yml  <- CI workflow and local Action smoke test
.claude-plugin/plugin.json       <- Claude Code plugin manifest
action.yml                       <- GitHub Actions Marketplace wrapper
.github/scripts/release-surface-check.sh <- Release-surface drift check
.github/scripts/action-security-check.sh <- Composite-action input safety regression
.github/scripts/test-validate.sh <- Validator hash-state regression suite
.github/scripts/test-standalone-verify.sh <- Standalone verifier pinning regression
verify.sh                        <- Zero-install wrapper pinned to canonical validate.sh
docs/state-of-skill-versioning-2026.md <- Dated ecosystem evidence note
skills/open/SKILL.md             <- /skill-provenance:open (verify bundle on session start)
skills/validate/SKILL.md         <- /skill-provenance:validate (hash/inventory check only)
skills/close/SKILL.md            <- /skill-provenance:close (update versions on session end)
skills/handoff/SKILL.md          <- /skill-provenance:handoff (generate handoff note)
skills/bootstrap/SKILL.md        <- /skill-provenance:bootstrap (version an unversioned bundle)
.well-known/assistant-guide.txt  <- GuideCheck assistant guide for bundle verification
.well-known/assistant-guide-manifest.txt <- GuideCheck sidecar manifest
AGENTIC_SURFACES.md              <- Agent-facing surface inventory and trust boundaries
skill-provenance.skill           <- Install this in Claude Settings -> Skills
skill-provenance/                <- Canonical source bundle (metadata mode)
  SKILL.md                       <- The skill definition (what the agent reads)
  agents/openai.yaml             <- Codex and ChatGPT display and trigger metadata
  references/                    <- Packaging, platform, trust, and standalone guidance
  README.md                      <- User guide: workflows, worked example, troubleshooting
  MANIFEST.yaml                  <- File inventory with roles, versions, hashes
  CHANGELOG.md                   <- Recent in-bundle history (last 5 entries)
  evals.json                     <- 53 core evaluation scenarios
  evals-distribution.json        <- 21 supplemental packaging/deployment/integrity evals
  validate.sh                    <- Local hash verification script
  package.sh                     <- Zero-dependency helper for derived copies
CHANGELOG.md                     <- Full append-only repo history
AGENTS.md                        <- Guide for agents working on this repo
CONTRIBUTING.md                  <- How to contribute
```

The directory is the canonical cross-platform source bundle. The `.skill` file is a Claude-compatible ZIP wrapper around it. The `.claude-plugin/` directory and `skills/` make this repo a Claude Code plugin, while `.codex-plugin/plugin.json` supplies Codex plugin package metadata. Five focused skills (`open`, `validate`, `close`, `handoff`, `bootstrap`) extract specific workflows from the canonical SKILL.md. If you keep a local `skills/skill-provenance` symlink for compatibility, it is ignored by git and is not part of the published repo.


## Evals

74 evaluation scenarios across two files: 53 core workflow evals in
[evals.json](skill-provenance/evals.json) and 21 supplemental
distribution/package/integrity evals in
[evals-distribution.json](skill-provenance/evals-distribution.json).

Generated install and publish artifacts now live in `build/` at the repo
root by default. The ClawHub upload folder is
`build/clawhub/skill-provenance/`, and `.gitignore` excludes `build/`
unless you explicitly want to track generated outputs.


## Usage guide

See the full [README.md](skill-provenance/README.md) inside the skill bundle for:

- Step-by-step bootstrap walkthrough with a worked example
- Surface-to-surface porting workflows (Chat -> Code, Code -> Chat, etc.)
- Troubleshooting common issues
- Reference links to Agent Skills documentation and ecosystem


## Related projects

- **GitHub `gh skill`** — GitHub CLI support for installing, pinning, and
  checking Agent Skills from GitHub source refs. Complements
  skill-provenance by tracking source origin while this repo tracks
  bundle-local file integrity and staleness.
- **ClawHub / OpenClaw registries** — Skill discovery, publishing, install
  trust, and registry version records. Complements skill-provenance by
  distributing packages while this repo keeps authoring bundles auditable.
- **[Skillman](https://github.com/pi0/skillman)** -- JS/TS skill manager (`npx skillman add`). Installs, updates, and organizes agent skills from npm and GitHub. Consumer-side; skill-provenance is author-side.
- **[Skillman (Python)](https://github.com/chrisvoncsefalvay/skillman)** -- Python CLI that installs and locks agent skills from GitHub repos (`skills.toml` + `skills.lock`). Consumer-side package manager for Python toolchains.
- **[Graceful Boundaries](https://github.com/snapsynapse/graceful-boundaries)** -- A specification for how services communicate operational limits to humans and autonomous agents. Also a PAICE.work project.


## Sponsor

Skill Provenance is free and open. If your team builds or distributes agent skills, consider [sponsoring this work](https://github.com/sponsors/snapsynapse) to keep it maintained across platforms. See [SPONSORS.md](SPONSORS.md).

## License

[MIT](LICENSE)


## About

Skill Provenance is a [PAICE.work](https://paice.work/) project. PAICE.work PBC is a public benefit corporation building infrastructure for productive collaboration between humans and autonomous agents. Trustworthy agent infrastructure requires knowing what you're running, where it came from, and whether it's current -- that's what this skill provides.


## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Compatibility reports for untested platforms are especially valuable.
