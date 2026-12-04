# Release provenance

Updated: 2026-12-04

## Purpose

This document classifies release surfaces before checksum or identity
attestation is added. It does not make `MANIFEST.yaml` a signature or trust
anchor. Publisher identity, bundle integrity, and runtime safety remain
separate claims.

## Artifact classes

| Surface | Class | Stable identity | Verification boundary |
|---|---|---|---|
| Tagged `skill-provenance/` directory | Canonical authored bundle | Exact Git tag and tree | Run the tagged `validate.sh`; compare the tag with the intended release |
| `skill-provenance.skill` | Stable portable release asset | Release tag, asset name, and SHA-256 digest | Compare archive inventory with the canonical bundle and verify its digest |
| `build/strict/skill-provenance/` | Derived transport | Canonical source tag plus packaging procedure | Rebuild with `package.sh strict` and validate the derived manifest |
| `build/clawhub/skill-provenance/` | Derived registry transport | Canonical source tag plus packaging procedure | Rebuild with `package.sh clawhub`; registry state is a separate publication record |
| `verify.sh` | Tagged repository entry point | Exact Git tag and pinned canonical-validator digest | Inspect the wrapper and validate its pinned digest before execution |
| `validator-releases.txt` | Published ledger of released validators | Validator SHA-256, first and last release tag, and status | Hash a validator and look the digest up; `release-surface-check.sh` checks every line against the tags |
| `action.yml` | Tagged repository entry point | Exact Git tag or immutable commit | Inspect the composite action and its delegated validator at that ref |
| ClawHub listing | Separately published registry copy | Registry version and publication record | Reconcile with the canonical source; do not assume it matches GitHub |

ClawHub package contents are determined by `package.sh`. ClawHub-generated
metadata such as a skill card is registry-owned and is not part of the
canonical authored bundle.

## Current release inventory

Release `v7.2.0` has one uploaded asset, `skill-provenance.skill`. Its
values, from the local build on 2026-12-04:

| Item | Value |
|---|---|
| `skill-provenance.skill` | 81,520 bytes, `sha256:70c78750cf853f0d3455d7dffde48a3261ffbf22de7f00685d615099d7ff42c3` |
| `skill-provenance/MANIFEST.yaml` | `sha256:ca74fa34cb2afe821a4ede4210397a539a8bd899c0e3188482484fed3312159c` |
| `skill-provenance/validate.sh` | `sha256:d71a95829c68cda1191887ca704ca9cb9b57e9a20adc0ed6508ee530f110c139` |
| `verify.sh` | `sha256:160700e30134ffdef800235a95e52b2c26281d294111fd88e0d6fed9f62bf620` |

ZIP entries carry timestamps, so the asset uploaded for `v7.2.0` is the
file committed at that tag, and its digest is compared with this table. The
7.2.0 wrapper fetches the validator from the `v7.2.0` tag. The `v7.1.0`
wrapper keeps working and keeps running the 7.1.0 validator, which
`validator-releases.txt` lists as `unsupported` from 7.2.0.

The previous release, `v7.1.0`, has one uploaded asset:

| Asset | Size | Local build digest |
|---|---:|---|
| `skill-provenance.skill` | 71,940 bytes | `sha256:4b98f1aad3fc3fedc07af55b80094a7c12582fa4a5a6399b4acb351598c28999` |

Tag `v7.0.2` was pushed without a GitHub release, so it has no uploaded
asset. The `skill-provenance.skill` committed at that tag is 66,490 bytes
with digest
`sha256:bf1eed581bcb2f21751b88fa12bc279da4abf60f73ed78f1ccb04930fedef68b`.
The previous published release, `v7.0.1`, carried a 65,027-byte archive with
digest
`sha256:be313c0cb41a8ddf3ae5eac535238a68a2ca019e6a6e44ac3124b9a525fc82fb`.

The `v7.1.0` tag also carries the standalone wrapper `verify.sh` with digest
`sha256:4dcbbec84328f8d348bca9056840d80d365ebd01decfbd3ffe944cef82080ef1`.
Download surfaces name that exact tag and show that digest. The wrapper
fetches the validator from the `v7.1.0` tag, the release whose
`validate.sh` matches its pin. The `v7.0.2` wrapper
(`sha256:a8b77531d61b072a35af67a1e4c302217c08f58f62947ad342864a4757572dad`)
keeps working: it fetches the `v7.0.1` validator.

Release `guidecheck-1.5.0` carries `assistant-guide.txt` (7,937 bytes,
`sha256:fc5529b550d169da858c382a930c2d253c1f6e61ebe5a0892b244a30d6d4ce82`)
and its `assistant-guide-manifest.txt` sidecar. It declares GuideCheck
profile 2.0.0. It applies to bundle release
`7.2.0` exactly. It clones tag `v7.2.0`, expects release commit
`b9542f8d3feae176b66487ce2c7d377172601fea`, pins `validate.sh` with
`exec-sha256` `d71a95829c68cda1191887ca704ca9cb9b57e9a20adc0ed6508ee530f110c139`,
and runs it with `--expect-manifest-sha256` set to
`ca74fa34cb2afe821a4ede4210397a539a8bd899c0e3188482484fed3312159c`.
`release-surface-check.sh` checks those four values against the published tag.

GuideCheck Level 4 needs the guide hash on a channel the web host does not
control. The intended channel is a DNS TXT record at
`_assistant-guide.skillprovenance.dev` with value
`v=1; sha256=<guide-sha256>; url=https://skillprovenance.dev/.well-known/assistant-guide.txt`.
It must be updated whenever a new guide is published.

The previous guide release, `guidecheck-1.4.0`, carried a 7,937-byte guide
with digest
`sha256:aa5073e648b98cd27b07d2376c13b1dcd6291cf3a667741a485cfb9c165da79b`
and pinned bundle release `7.1.0` the same way. The one before it,
`guidecheck-1.3.0`, carried a 6,973-byte guide
with digest
`sha256:0a8d445b0e3ca350ec8d130adabca4f275634a9ac40b32e77200aef22657c362`.
It cloned the default branch and ran that checkout's validator unpinned.

The canonical source archive generated by GitHub and repository entry points
are available through the tag, but they are not additional uploaded assets.

## Future identity-chain design

Before adding keyless signing or GitHub artifact attestations:

1. Decide whether the stable subjects are the canonical tagged tree, the
   `.skill` asset, or both.
2. Generate checksums from the release workflow, not from an unrelated local
   build.
3. Bind each attestation to the artifact digest, repository, workflow identity,
   and release ref.
4. Verify the published result from a clean temporary download.
5. Keep consumer guidance explicit that publisher identity does not establish
   skill safety.

Detached signatures for derived transports remain a later roadmap item unless
those transports become intentionally published release assets.
