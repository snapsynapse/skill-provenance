# Roadmap

## Now

- Collect compatibility and verified-adoption reports using the tracked
  evidence contract. Keep verified adoption at zero until a report satisfies
  the identity, version, surface, and reproducibility requirements.
- Reconcile the separately published ClawHub copy after its user-controlled
  license attestation and upload boundary are completed.
- Dogfood manifests across portfolio skills and invite qualifying adopters to
  use the repository issue form.
- Use the dated skill-version drift evidence for targeted registry and
  toolmaker interop, keeping reported observations distinct from live metrics.
  Current thread state, the smallest unresolved gap, and the minimal
  provenance contract are in `docs/standards-integration-status.md`.
- `main` branch governance is in place as of 2026-11-22: a ruleset requires
  a pull request, the `validate` check, and signed commits, and blocks force
  pushes and deletion, with no bypass actors. Third-party GitHub Actions are
  pinned to immutable commits as of 2026-11-08. The 7.1.0
  release closed the validator items from the 2026-11-22 audit, and
  GuideCheck guide 1.4.0 pins the release it verifies, and guide 1.5.0
  moves that pin to 7.2.0. The 7.2.0 release
  makes the validator identify itself and publishes a ledger of released
  validator digests, the first step toward an update and revocation channel
  from the 2026-12-03 audit.
  It also adds approval binding: a pass can require the manifest digest to
  be in a list of approved digests kept outside the bundle, and the action
  reads that list from the base branch on pull requests. Detached signatures
  stay under Later.
  A sample Claude Code hook enforces the approved list before a skill
  loads, and the adversarial agent evals were run against one model for
  the first time (10 of 10 on 2026-12-04); rerun them each release and on
  more than one model.
  Still open: build
  release assets in CI with provenance, and publish the guide hash as a
  DNS TXT anchor at `_assistant-guide.skillprovenance.dev` so the guide
  reaches GuideCheck Level 4 under profile 2.0.0.

## Adoption evidence gate

After the 7.0.0 release is public, measure verified adopters, GitHub Agent
Skill discovery, registry interest, and interop responses before adding a new
service surface. Lack of evidence should defer expansion rather than create a
parallel monitoring or packaging system.

## Later

- **Multi-bundle workspace support**: Track multiple skill bundles in a
  monorepo with a single plugin instance.
- **Detached manifest signatures**: Add an optional interoperable trust layer
  without turning the zero-dependency integrity checker into a PKI client.
- **Release identity attestations**: After stable subjects are reviewed, bind
  their digests to the repository, workflow identity, and release ref, then
  verify from a clean download.
- **Registry and package-manager interop**: Preserve portable bundle identity
  while leaving install resolution and consumer lockfiles to their owners.
- **Citation publication**: Commits and bundle release tags are SSH-signed
  as of v7.0.0. Consider one Zenodo record only after choosing the archival
  subject; add a DOI to `CITATION.cff` only after it resolves.
- **OpenSSF programs**: Re-run Scorecard after material gaps are addressed and
  begin Best Practices review only after the release-provenance story is
  coherent. Do not publish a badge from the 2026-09-05 local baseline.

## Not Yet

- **MCP server**: Programmatic verify/audit endpoint for CI pipelines
  and external tooling.
- **PostToolUse hook for auto-hash**: Automatically recompute SHA-256
  in MANIFEST.yaml when SKILL.md is edited. Deferred until there is a safe
  design that avoids silent manifest churn and preserves stale-file intent.
