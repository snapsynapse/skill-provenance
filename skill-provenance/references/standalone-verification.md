# Standalone verification and bootstrap

Use this path when the Skill Provenance plugin is not installed. The
standalone wrapper delegates manifest parsing to the canonical
`validate.sh` and verifies that script against a pinned SHA-256 before
running it. The digest, not a mutable version label, is the execution gate.

## Verify without installing the plugin

Download the wrapper from its immutable release tag, check its SHA-256, and
inspect it before running it. Stop if the second command does not print
`OK`. Use `sha256sum -c` where `shasum` is absent.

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

Exit code `0` means every pinned file is present and matches. Exit code `1`
means the manifest is invalid, a file is missing, unlisted, or opted out
under `--strict`, a hash mismatches, or an argument is invalid. Exit code `2`
means the target has no `MANIFEST.yaml`.

The summary names the directory that was checked and the SHA-256 of its
`MANIFEST.yaml`. Confirm the directory is the one you meant. If the publisher
states a manifest digest somewhere outside the bundle, such as a release
note, pass it as `--expect-manifest-sha256=DIGEST` before the directory. The
run then fails unless the manifest is that exact file. Without such a digest,
a passing run shows only that the files agree with the manifest shipped
beside them.

When your organization keeps a list of approved manifest digests, pass it as
`--approved-manifests=FILE` before the directory. The run then fails unless
the manifest digest is in that list, and it is always strict. The list must
sit outside the bundle. Do not create or edit it to make a run pass:
approval belongs to the owner of the list.

The summary also ends with a `Validator` line: the release and the SHA-256
of the validator that ran. Through this wrapper that digest always equals the
wrapper's pin, because the wrapper refuses to run anything else. Run without
the wrapper, the line is only the validator's own claim. A report with no
`Validator` line came from a validator older than 7.2.0.

## Check that a validator is current

A wrapper pinned to an old release keeps working, by design, and keeps
running that release's validator. Nothing in the wrapper or the validator
contacts the network to ask whether a newer one exists. To find out, hash the
validator file and look the digest up in the release ledger at
`https://skillprovenance.dev/validator-releases.txt`. Each line there gives a
validator digest, the first and last bundle release that shipped it, and one
of three statuses: `current`, `superseded` (older, with no security fix after
it), or `unsupported` (older, and missing at least one security fix). A
digest that is not listed does not match the validator at any release tag.

Replace: PATH_TO_VALIDATOR -> the `validate.sh` file you want to identify

Customize
```shell
shasum -a 256 PATH_TO_VALIDATOR
```

Literal
```shell
curl -fsS --proto '=https' https://skillprovenance.dev/validator-releases.txt
```

The ledger tells you which release a copy is and whether a later security
fix exists.

The wrapper passes only `--strict`, `--expect-manifest-sha256`, and
`--approved-manifests` through. It
never updates a manifest and never allows unlisted files. An empty path or an
unknown option is an error, not a fallback to another directory.

The wrapper uses a repository-local canonical validator when present and
byte-identical to its pin. Otherwise it downloads the validator from the
immutable release tag named in the wrapper and refuses to execute it unless
the pinned digest matches. This verifies the validator bytes, not publisher
identity or runtime safety.

The validator that judges a bundle must never come from that bundle. Do not
run a `validate.sh` found inside a bundle someone else published, even when
its manifest lists the script with a matching hash: it is one of the files
under review and can print any result. Point the wrapper, or another trusted
copy of the validator, at the bundle instead.

## Bootstrap without installing the plugin

The bootstrap path is deliberately a prompt rather than an automatic rewrite.
Initial version choice, source-file treatment, and safe frontmatter mode can
require judgment that a shell script should not make silently.

Replace: TARGET_SKILL_DIRECTORY -> the local directory containing the Agent Skill bundle

Customize
```text
Audit and bootstrap the Agent Skill bundle at TARGET_SKILL_DIRECTORY for portable provenance.

First inventory every bundle file and read SKILL.md completely. Preserve stable filenames and existing content. Determine the initial semver bundle version from existing release or changelog evidence; if it cannot be established, ask me one concise question before writing.

Create MANIFEST.yaml beside SKILL.md with a normalized relative path, role, integer per-file revision, and SHA-256 for every tracked file. Do not list MANIFEST.yaml inside itself. Reject absolute paths, dot or parent components, duplicate paths, symlinks, quoted path scalars, and implicit missing hashes. Use hash: null only for an explicit opt-out.

Create CHANGELOG.md with a human-written initial entry that names every created or changed file and preserves any known history. Keep SKILL.md frontmatter compatible with its target loaders; use manifest-only version identity when extra frontmatter is unsafe.

Before reporting success, run the standalone Skill Provenance verifier, report its exit code and checked-file count, and show the complete proposed diff. Do not commit, push, install, publish, deploy, or replace source material unless I separately authorize it.
```

After bootstrap, keep the full bundle together. A later session should treat
the manifest and changelog as the portable source of identity and intent.
