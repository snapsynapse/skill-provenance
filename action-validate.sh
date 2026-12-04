#!/usr/bin/env bash
# Entry point for the Skill Provenance composite action.
#
# Inputs arrive only through environment variables set in action.yml, never
# through expression interpolation inside a shell command. The bundle path is
# passed after `--`, so an empty or option-shaped value fails instead of
# selecting some other directory or changing validator behavior.
#
# Environment:
#   BUNDLE_PATH                Directory containing MANIFEST.yaml (required)
#   STRICT                     "true" to fail on hash: null opt-outs
#   EXPECTED_MANIFEST_SHA256   Optional manifest digest obtained out of band
#   APPROVED_MANIFESTS         Optional path of a list of approved manifest
#                              digests; the run fails unless the manifest
#                              digest is listed
#   APPROVED_MANIFESTS_SOURCE  Where that list is read from: "base-branch",
#                              "file", or "auto" (the default)
#   GITHUB_BASE_REF            Set by the runner on pull request events
#   GITHUB_SERVER_URL          Set by the runner; with GITHUB_REPOSITORY it
#   GITHUB_REPOSITORY          names the repository the pull request targets
#   GITHUB_WORKSPACE           Set by the runner; the checked-out repository
#   GITHUB_OUTPUT              Set by the runner; receives manifest-sha256
#
# On a pull request the checked-out files are the pull request's own, so a
# list read from them could be edited by the change it is meant to gate.
# With "auto" the list is therefore read from the tip of the base branch on
# pull request events and from the checked-out files on every other event.
#
# The base branch is fetched from the repository the runner names, never
# from a remote name such as `origin`. A checkout can point `origin` at the
# pull request's fork, and without a remote of that name git would read a
# directory called `origin` from the working tree.

set -euo pipefail

export LC_ALL=C
export LANG=C

ACTION_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VALIDATOR="$ACTION_DIR/skill-provenance/validate.sh"
BUNDLE_PATH="${BUNDLE_PATH-}"
STRICT="${STRICT-false}"
EXPECTED_MANIFEST_SHA256="${EXPECTED_MANIFEST_SHA256-}"
APPROVED_MANIFESTS="${APPROVED_MANIFESTS-}"
APPROVED_MANIFESTS_SOURCE="${APPROVED_MANIFESTS_SOURCE-auto}"
APPROVED_TEMP=""
APPROVED_SHOWN=""

cleanup() {
  if [ -n "$APPROVED_TEMP" ] && [ -f "$APPROVED_TEMP" ]; then
    rm -f "$APPROVED_TEMP"
  fi
}

trap cleanup EXIT

fail() {
  echo "ERROR: $*"
  exit 1
}

declare -a validator_args=()

case "$STRICT" in
  true)
    validator_args+=(--strict)
    ;;
  false|"")
    ;;
  *)
    fail "strict must be true or false"
    ;;
esac

if [ -n "$EXPECTED_MANIFEST_SHA256" ]; then
  validator_args+=("--expect-manifest-sha256=$EXPECTED_MANIFEST_SHA256")
fi

case "$APPROVED_MANIFESTS_SOURCE" in
  auto|"")
    if [ -n "${GITHUB_BASE_REF-}" ]; then
      approved_source="base-branch"
    else
      approved_source="file"
    fi
    ;;
  base-branch|file)
    approved_source="$APPROVED_MANIFESTS_SOURCE"
    # Naming a source without a list is a broken workflow, not a request to
    # skip the approval check.
    if [ -z "$APPROVED_MANIFESTS" ]; then
      fail "approved-manifests-source is set but approved-manifests is empty"
    fi
    ;;
  *)
    fail "approved-manifests-source must be auto, base-branch, or file"
    ;;
esac

# Run git inside the checked-out repository. Only a repository with a real
# .git is accepted: a bare repository layout found in the working tree is the
# pull request's own content, and its config could name commands to run.
APPROVED_REPOSITORY=""
repo_git() {
  git -c safe.bareRepository=explicit -C "$APPROVED_REPOSITORY" "$@"
}

# Read the approved list from the tip of the base branch into a temporary
# file. The pull request's own copy of the list is never consulted, and the
# tip is looked up at run time so a re-run sees an approval added after the
# pull request was opened.
read_approved_from_base_branch() {
  local list_path="$1"
  local base_ref="${GITHUB_BASE_REF-}"
  local base_url=""
  local base_commit=""
  local tip_lines=""
  local entry=""
  local -a fetch_args=(--quiet --no-tags)

  APPROVED_REPOSITORY="${GITHUB_WORKSPACE:-$PWD}"

  if [ -z "$base_ref" ]; then
    fail "approved-manifests-source is base-branch, but this run has no base branch (GITHUB_BASE_REF is empty)"
  fi
  if [ -z "${GITHUB_SERVER_URL-}" ] || [ -z "${GITHUB_REPOSITORY-}" ]; then
    fail "approved-manifests cannot be read from the base branch: GITHUB_SERVER_URL and GITHUB_REPOSITORY, which the runner sets, are needed to name the repository"
  fi
  base_url="${GITHUB_SERVER_URL%/}/$GITHUB_REPOSITORY"
  if ! [[ "$base_url" =~ ^[a-z][a-z0-9+.-]*://[^[:space:][:cntrl:]]+$ ]]; then
    fail "GITHUB_SERVER_URL and GITHUB_REPOSITORY do not form a repository URL"
  fi

  list_path="${list_path#./}"
  case "$list_path" in
    ""|/*|.|./*|*/.|*/./*|..|../*|*/..|*/../*|*//*|*/)
      fail "approved-manifests must be a normalized path relative to the repository root when it is read from the base branch"
      ;;
  esac
  if [[ "$list_path" == *[^[:print:]]* ]] || [[ "$base_ref" == *[^[:print:]]* ]]; then
    fail "approved-manifests and the base branch name must be printable ASCII when the list is read from the base branch"
  fi

  command -v git >/dev/null 2>&1 ||
    fail "git is needed to read approved-manifests from the base branch"
  repo_git rev-parse --git-dir >/dev/null ||
    fail "approved-manifests cannot be read from the base branch: git could not open the workspace as a repository"
  git check-ref-format "refs/heads/$base_ref" ||
    fail "the base branch name is not a valid branch name"

  # Ask the repository for the tip. A pattern given to ls-remote also matches
  # longer names that end with it, such as a branch literally called
  # refs/heads/NAME, so only the line with the exact name is used.
  tip_lines="$(GIT_TERMINAL_PROMPT=0 repo_git ls-remote "$base_url" "refs/heads/$base_ref")" ||
    fail "the base branch $base_ref could not be read from $base_url"
  base_commit="$(
    printf '%s\n' "$tip_lines" |
      awk -v ref="refs/heads/$base_ref" '$2 == ref { print $1; exit }'
  )"
  if ! [[ "$base_commit" =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]]; then
    fail "the base branch $base_ref does not exist in $base_url"
  fi

  # Fetch only when the commit is missing, and never shorten history that is
  # already present: a full clone stays full, and a shallow clone that already
  # holds the tip is left alone.
  if ! repo_git cat-file -e "$base_commit^{commit}" 2>/dev/null; then
    if [ "$(repo_git rev-parse --is-shallow-repository 2>/dev/null)" = "true" ]; then
      fetch_args+=(--depth=1)
    fi
    GIT_TERMINAL_PROMPT=0 repo_git fetch "${fetch_args[@]}" "$base_url" "refs/heads/$base_ref" ||
      fail "the base branch $base_ref could not be fetched from $base_url"
    base_commit="$(repo_git rev-parse --verify --quiet 'FETCH_HEAD^{commit}')" ||
      fail "the fetched base branch $base_ref does not name a commit"
  fi

  # A symlink is stored as a blob holding its target, and a directory is a
  # tree. Only a regular file is a list.
  entry="$(repo_git ls-tree "$base_commit" -- "$list_path" 2>/dev/null || true)"
  case "${entry%% *}" in
    100644|100755)
      ;;
    *)
      echo "ERROR: $list_path is not a regular file on the base branch $base_ref at $base_commit"
      echo "A pull request cannot supply its own approved list. Add the list on the base branch first."
      exit 1
      ;;
  esac

  APPROVED_TEMP="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/skill-provenance-approved.XXXXXX")"
  repo_git cat-file blob "$base_commit:$list_path" > "$APPROVED_TEMP" ||
    fail "$list_path could not be read from the base branch $base_ref at $base_commit"
  APPROVED_SHOWN="$list_path on base branch $base_ref"
  echo "Approved list: $list_path from base branch $base_ref of $base_url at $base_commit"
}

if [ -n "$APPROVED_MANIFESTS" ]; then
  if [ "$approved_source" = "base-branch" ]; then
    read_approved_from_base_branch "$APPROVED_MANIFESTS"
    validator_args+=("--approved-manifests=$APPROVED_TEMP")
  else
    echo "Approved list: read from the checked-out file"
    if [ -n "${GITHUB_BASE_REF-}" ]; then
      echo "WARNING: on a pull request the checked-out files can be the pull request's own. Use this source only for a list checked out from somewhere the pull request cannot change."
    fi
    validator_args+=("--approved-manifests=$APPROVED_MANIFESTS")
  fi
fi

if [ -z "$BUNDLE_PATH" ]; then
  fail "bundle-path is empty"
fi

set +e
output="$("$VALIDATOR" ${validator_args[@]+"${validator_args[@]}"} -- "$BUNDLE_PATH")"
status="$?"
set -e

# The validator was given a temporary copy of the list. Name the list itself
# in the report, so the record of what approved the bundle outlives the run.
# Plain prefix and suffix removal is used because quoting inside a pattern
# substitution's replacement differs between Bash versions.
if [ -n "$APPROVED_TEMP" ] && [ -n "$APPROVED_SHOWN" ]; then
  renamed=""
  while [[ "$output" == *"$APPROVED_TEMP"* ]]; do
    renamed+="${output%%"$APPROVED_TEMP"*}$APPROVED_SHOWN"
    output="${output#*"$APPROVED_TEMP"}"
  done
  output="$renamed$output"
fi

printf '%s\n' "$output"

# Publish the digest of the manifest that was checked. A later job or a
# required reviewer can compare it with a value recorded outside the bundle.
manifest_sha256="$(
  printf '%s\n' "$output" |
    awk '/^Manifest sha256:[a-f0-9]+$/ { sub(/^Manifest sha256:/, ""); digest = $0 } END { print digest }'
)"
if [ -n "${GITHUB_OUTPUT-}" ] && [[ "$manifest_sha256" =~ ^[a-f0-9]{64}$ ]]; then
  printf 'manifest-sha256=%s\n' "$manifest_sha256" >> "$GITHUB_OUTPUT"
fi

exit "$status"
