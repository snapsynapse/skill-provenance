# Project Context: Skill Provenance

## What this is

Skill Provenance is a metaskill (an Agent Skill about managing Agent Skills)
that adds portable version tracking, staleness detection, and SHA-256
integrity verification to Agent Skill bundles. It solves version confusion
when a skill bundle (`SKILL.md`, evals, scripts, docs) moves across local
folders, registries (ClawHub), platform uploads (Claude Settings UI), and
multi-agent sessions (Claude, Codex, Gemini CLI, OpenClaw agents).

Distributed as:
- A Claude Code plugin (`/plugin install skill-provenance@snapsynapse-skill-provenance`)
- A Codex plugin package manifest and a GitHub CLI-installable Agent Skill
- A standalone `.skill` file for the Claude Settings UI (and Perplexity Computer,
  renamed to `.zip`)
- A GitHub Action (`action.yml`) for CI-side bundle validation
- Source on ClawHub and GitHub

## Audience

Authors and teams who build, distribute, or run Agent Skills across multiple
surfaces (Chat, Code, Cowork, API) and non-Claude platforms, and need to
know a bundle they're editing or installing is the version they trust and
hasn't silently drifted. Secondary audience: agents themselves (Claude,
Codex, Gemini CLI, OpenClaw) reading `AGENTS.md`/`CLAUDE.md`/`GEMINI.md` for
how to work on this repo, and the bundled `skill-provenance/SKILL.md` for
how to apply the versioning protocol to *other* skill bundles they touch.

## Style / tone

Direct, technical, no marketing fluff. README uses comparison tables against
adjacent tools (`gh skill`, ClawHub, Claude Skills API, Skillman) rather than
vague claims. Docs favor concrete before/after examples over abstract
description (see the `SKILL_v4.md` → `SKILL.md`/`MANIFEST.yaml` snippet in
`README.md`). Security-conscious: `SECURITY.md` exists, CI includes an
`action-security-check.sh`, and recent changelog entries are hardening fixes
(fail-closed hash verification, safe input transport) rather than features.

## Key URLs

- Canonical site: https://skillprovenance.dev/
- Repo: https://github.com/snapsynapse/skill-provenance
- ClawHub listing: https://clawhub.ai/snapsynapse/skills/skill-provenance
- Assistant guide (pre-install verification): https://skillprovenance.dev/.well-known/assistant-guide.txt
- Releases: https://github.com/snapsynapse/skill-provenance/releases

## Current status (as of 2026-12-04 release preparation)

- Bundle 7.2.0 (2026-12-04) answers the first High
  finding of the 2026-12-03 audit: the validator names its own release and
  SHA-256 in every report and for `--version`, `validator-releases.txt`
  lists every released validator digest with a status, SECURITY.md lists
  the security fixes by release, and the README says how to keep each
  install surface current. It also answers the second High finding: a pass
  can be bound to a list of approved manifest digests kept outside the
  bundle (`--approved-manifests`, the action's `approved-manifests` input
  read from the base branch on pull requests, and the wrapper's
  pass-through). For the third High finding it ships a sample Claude Code
  hook, `examples/claude-code/skill-gate.sh`, that enforces the approved
  list before a skill's instructions load, and records the first model run
  of the adversarial agent evals. The hook is a sample for Claude Code with
  a defined scope; its README says how it was tested.
- The bundle release before it is 7.1.0, the validator hardening release
  from the 2026-11-22 audit: strict mode, an out-of-band manifest digest
  check, rejection of empty or option-shaped paths and of a symlinked
  manifest, escaped manifest text in output, and new action inputs and
  output. 7.0.2 (tag only, no GitHub release) made agents use a trusted
  validator and bound `verify.sh` to release tags.
  7.0.0 made the manifest inventory complete: unlisted files beneath the
  bundle root fail verification unless `--allow-unlisted` is given. That was
  a breaking change for bundles that previously passed with extra files.
- The validator fails closed on unsafe or ambiguous paths, duplicate
  entries, manifest-listed symlinks, unsupported inventory syntax, and
  unlisted entries.
  Packaging reuses that validator policy at each derived-package boundary.
- Coverage is 53 core and 21 supplemental evals, 74 total, plus executable
  validator, action-input, packaging, and release-surface regression checks.
- The GitHub Marketplace validation action is publicly listed and the stable
  action reference in public docs is `snapsynapse/skill-provenance@v7.2.0`.
- GitHub Agent Skill validation and exact-tag preview pass, and `gh skill
  search skill-provenance` returns this repository. The GitHub release carries
  the validated `.skill` archive.
- The ClawHub listing remains a separately published registry copy and may lag
  the canonical GitHub release.
- Current adoption work is portfolio dogfooding, verified-adopter evidence,
  GitHub Agent Skill publication, and targeted registry/toolmaker interop.
- Root `CITATION.cff` supplies citation metadata without claiming a DOI.
  `docs/adoption-evidence.md` defines verified adoption and records the current
  qualifying count. `docs/release-provenance.md` classifies canonical, stable,
  derived, repository-entry, and registry surfaces.
- Health verdict: healthy and actively maintained. See root `CLAUDE.md` for
  full agent-facing build, test, and release conventions.

## Documentation authority and taxonomy

| Scope | Authoritative source |
|---|---|
| Canonical bundle behavior and instructions | `skill-provenance/SKILL.md` and its routed references |
| Bundle identity, inventory, hashes, and validation attestations | `skill-provenance/MANIFEST.yaml` |
| Complete release history | Root `CHANGELOG.md` |
| Portable recent release history | `skill-provenance/CHANGELOG.md` |
| Current repository state and documentation routing | `PROJECT_CONTEXT.md` |
| Intended future work | `ROADMAP.md` |
| Agent-facing and executable trust boundaries | `AGENTIC_SURFACES.md` |
| Search policy and provider action ledger | `ops/search-indexing.md` and dated `ops/search/` evidence |
| Dated ecosystem observations | `docs/`; each note must preserve its source and measurement boundary |
| Adoption classification and ledger | `docs/adoption-evidence.md` |
| Release artifact classification | `docs/release-provenance.md` |
| Read-only trust-control evidence | `audits/`; each record states whether it is official or local |

Root documentation and `skill-provenance/references/` are maintained
references. `docs/` contains dated evidence notes, `ops/` contains operational
policy and evidence, and `handoffs/` is a temporary queue rather than history.
This file is the documentation index while those folders remain small. If a
folder grows beyond a few independently maintained documents, add a local
index before relying on bulk documentation audits.

Root reference documents do not require frontmatter. Bundle documentation
uses the per-file integer revision and hash recorded in `MANIFEST.yaml`;
`ops/search-indexing.md` keeps its existing title, purpose, status, updated,
owner, and open-task fields. Verify documentation claims with
`validate.sh`, `release-surface-check.sh`, and the offline search contract
before treating them as current. Migrate durable handoff content to the
authority above, then remove the temporary handoff rather than archiving it.
