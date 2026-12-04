#!/bin/bash -p
# skill-gate.sh: sample Claude Code hook that verifies a skill before its
# instructions are loaded, and blocks the load when verification fails.
#
# This is a SAMPLE. It shows how to turn Skill Provenance verification from
# advice an agent may follow into a check the harness enforces. Read
# examples/claude-code/README.md for its setup and scope before relying on
# it. Zero dependencies beyond bash, awk, find, head, tr, and the
# validator.
#
# Hook use (reads the hook's JSON on standard input). Start it without a
# shell and in Bash's privileged mode, as the settings samples do:
#   /bin/bash -p skill-gate.sh --validator=/abs/validate.sh [options]
# Manual use:
#   /bin/bash -p skill-gate.sh --validator=/abs/validate.sh [options] --check NAME
#
# Options:
#   --validator=PATH           Trusted validate.sh, absolute path (required).
#   --validator-sha256=HEX     Refuse to run unless the validator has this
#                              SHA-256.
#   --approved-manifests=FILE  Absolute path of a list of approved manifest
#                              digests. With it a skill must be approved;
#                              without it a skill must only verify strictly.
#   --skill-root=DIR           Extra directory that holds skill directories
#                              and that you control (repeatable, absolute).
#   --allow-unverified=NAME    Allow this exact name without verifying the
#                              copies outside the project, for built-in
#                              commands and for plugins governed elsewhere.
#                              NAME may be PLUGIN:* (repeatable).
#   --nested-depth=N           Look for nested .claude directories only N
#                              levels below the project directory. The
#                              default is the whole tree. 0 turns the search
#                              off. Any limit leaves deeper skills unchecked.
#   --show-paths               Name directories in the reason. For a person
#                              at a terminal; leave it out of a hook command.
#   --check NAME               Decide for NAME as if the model had asked for
#                              it, using the current directory as the project.
#
# All settings are options, never environment variables: the command line
# sits in settings an administrator can lock, and the environment does not.
# The script does not rely on the environment it is started in: it refuses
# to run outside privileged mode, which ignores shell options, startup
# files, and functions arriving through the environment, and then starts
# itself again with an environment it built.
#
# What is checked on every gated event:
#   1. Every directory inside a project-level skills directory must verify
#      as a bundle. Project files are the part a repository or pull request
#      controls, and Claude Code does not tell a hook which directory answers
#      to a name, so one unverified project skill blocks every skill load in
#      that project.
#   2. Every skill outside the project that answers to the requested name,
#      by directory name or by the `name` in its SKILL.md, must verify,
#      unless the name was given with --allow-unverified.
#   3. When the model asks for a skill, some directory must answer to the
#      name, or the name must be allowed. A typed command with no skill
#      directory is let through: custom commands are not skill bundles.
#
# Exit codes: 0 = allow, 2 = block with the reason on standard error.
# Every error, including one inside this script, exits 2.

export LC_ALL=C
export LANG=C

set -uo pipefail

# Put the shell options this script depends on at their defaults: with
# globbing off, or with a failed glob treated as an error, directories would
# be skipped without a word. Privileged mode, required below, already ignores
# options that arrive through the environment (SHELLOPTS, BASHOPTS).
set +f
shopt -u failglob nullglob dotglob nocaseglob nocasematch 2>/dev/null || true

# A reader that has gone away must not turn a block into some other status,
# and neither must a signal such as the one sent when a hook times out.
trap '' PIPE
trap 'exit 2' TERM INT HUP

block() {
  printf 'skill-provenance gate: %s\n' "$*" >&2
  exit 2
}

# Fail closed: whatever goes wrong, the hook must not exit with a status
# that Claude Code treats as "carry on".
finish() {
  local status="$?"
  if [ "$status" -ne 0 ] && [ "$status" -ne 2 ]; then
    printf 'skill-provenance gate: internal error; the skill was not verified\n' >&2 || true
    exit 2
  fi
}
trap finish EXIT

# ---------------------------------------------------------------------------
# Environment. Nothing above this line runs a program or reads a variable
# that the environment supplies.
# ---------------------------------------------------------------------------
case "$-" in
  *p*) ;;
  *) block "this script must be started as 'bash -p' (see examples/claude-code/README.md); no skill was verified" ;;
esac

# Everything the script and the validator run would inherit the environment:
# a search path, library and interpreter settings, functions exported under a
# command's name. None of it is examined. The script starts itself again with
# an environment made of a fixed PATH and the few values it reads, and the
# marker for "already done" is an argument, which the environment cannot set.
if [ "${1-}" != "--clean-environment" ]; then
  declare -a clean_environment=("PATH=/usr/bin:/bin")
  for keep in HOME CLAUDE_CONFIG_DIR CLAUDE_PROJECT_DIR TMPDIR PWD; do
    if [ -n "${!keep-}" ]; then
      clean_environment+=("$keep=${!keep}")
    fi
  done
  # With execfail set, a failed exec returns instead of ending the script
  # with a status of its own, and the line after it is reached only then.
  shopt -s execfail
  # shellcheck disable=SC2093
  exec /usr/bin/env -i "${clean_environment[@]}" "$BASH" -p "$0" --clean-environment "$@"
  block "the environment could not be reset; no skill was verified"
fi
shift

VALIDATOR=""
VALIDATOR_SHA256=""
APPROVED_LIST=""
CHECK_NAME=""
NESTED_DEPTH=""
SHOW_PATHS=0
declare -a EXTRA_ROOTS=()
declare -a ALLOWED=()
expect_check_name=0

# An option that is present but empty, or given twice, is a broken setup.
# Treating it as absent would switch a check off without a word.
once() {
  [ -z "$1" ] || block "an option was given twice; the gate is misconfigured and blocks every skill"
}

for arg in "$@"; do
  if [ "$expect_check_name" -eq 1 ]; then
    CHECK_NAME="$arg"
    expect_check_name=2
    continue
  fi
  case "$arg" in
    --*=) block "an option was given an empty value; the gate is misconfigured and blocks every skill" ;;
    --validator=*) once "$VALIDATOR"; VALIDATOR="${arg#--validator=}" ;;
    --validator-sha256=*) once "$VALIDATOR_SHA256"; VALIDATOR_SHA256="${arg#--validator-sha256=}" ;;
    --approved-manifests=*) once "$APPROVED_LIST"; APPROVED_LIST="${arg#--approved-manifests=}" ;;
    --skill-root=*) EXTRA_ROOTS+=("${arg#--skill-root=}") ;;
    --allow-unverified=*) ALLOWED+=("${arg#--allow-unverified=}") ;;
    --nested-depth=*) once "$NESTED_DEPTH"; NESTED_DEPTH="${arg#--nested-depth=}" ;;
    --show-paths) SHOW_PATHS=1 ;;
    --check) expect_check_name=1 ;;
    --clean-environment) block "an option reserved for this script was given; the gate is misconfigured and blocks every skill" ;;
    *) block "unknown option; the gate is misconfigured and blocks every skill" ;;
  esac
done

[ "$expect_check_name" -ne 1 ] || block "--check needs a skill name"

for tool in awk find head tr; do
  command -v "$tool" >/dev/null 2>&1 ||
    block "$tool is not available; no skill can be verified"
done

# Configuration is checked before anything else, so a broken setup blocks
# instead of quietly allowing.
case "$VALIDATOR" in
  /*) ;;
  *) block "--validator must be an absolute path; a relative one would be resolved inside the project" ;;
esac
if [ ! -f "$VALIDATOR" ] || [ ! -r "$VALIDATOR" ]; then
  block "the validator cannot be read; no skill can be verified"
fi
if [ -n "$APPROVED_LIST" ]; then
  case "$APPROVED_LIST" in
    /*) ;;
    *) block "--approved-manifests must be an absolute path" ;;
  esac
  if [ ! -e "$APPROVED_LIST" ] || [ -d "$APPROVED_LIST" ] || [ ! -r "$APPROVED_LIST" ]; then
    block "the approved list cannot be read; no skill can be approved"
  fi
fi
for root in ${EXTRA_ROOTS[@]+"${EXTRA_ROOTS[@]}"}; do
  case "$root" in
    /*) ;;
    *) block "--skill-root must be an absolute path" ;;
  esac
  [ -d "$root" ] || block "a --skill-root directory does not exist; the gate is misconfigured and blocks every skill"
done
if [ -n "$NESTED_DEPTH" ] && ! [[ "$NESTED_DEPTH" =~ ^[0-9]{1,3}$ ]]; then
  block "--nested-depth must be a number from 0 to 999"
fi

if command -v shasum >/dev/null 2>&1; then
  sha256_hash() { shasum -a 256 < "$1" | awk '{print $1}'; }
elif command -v sha256sum >/dev/null 2>&1; then
  sha256_hash() { sha256sum < "$1" | awk '{print $1}'; }
else
  block "neither shasum nor sha256sum found"
fi

if [ -n "$VALIDATOR_SHA256" ]; then
  if ! [[ "$VALIDATOR_SHA256" =~ ^[a-f0-9]{64}$ ]]; then
    block "--validator-sha256 needs 64 lowercase hex characters"
  fi
  actual_validator_sha256="$(sha256_hash "$VALIDATOR")" || block "the validator could not be hashed"
  if [ "$actual_validator_sha256" != "$VALIDATOR_SHA256" ]; then
    block "the validator does not match its pinned SHA-256; no skill can be verified"
  fi
fi

# A skill or command name: one to three parts joined by ':', each made of
# letters, digits, '.', '_' and '-'. Anything else is refused, so a name is
# always safe to print and to compare.
NAME_PART='[A-Za-z0-9][A-Za-z0-9._-]{0,127}'
valid_name() {
  [[ "$1" =~ ^${NAME_PART}(:${NAME_PART}){0,2}$ ]]
}

# Read one string field from the hook's JSON without a JSON parser. A key
# follows '{' or ',' and opens with a bare quote. Inside a JSON string every
# quote is written \", so that sequence cannot occur in a value. The key must
# occur exactly once and its value must be a plain string with no escapes;
# anything else is treated as unreadable. The count and the match use the
# same pattern, with the only whitespace JSON has once line breaks are
# spaces: space and tab.
# Sets FIELD. Returns 0 when read, 1 when the key is absent, 2 otherwise.
HOOK_INPUT=""
FIELD=""
json_string_field() {
  local key="$1"
  local keys=""
  local blank=$' \t'
  local value_pattern="[{,][$blank]*\"$key\"[$blank]*:[$blank]*\"([^\"\\\\]*)\""

  FIELD=""
  # Counting in awk is linear in the input. Doing it in the shell is not.
  keys="$(
    printf '%s\n' "$HOOK_INPUT" |
      awk -v key="$key" '
        BEGIN { pattern = "[{,][ \t]*\"" key "\"[ \t]*:" }
        { count += gsub(pattern, "&") }
        END { print count + 0 }
      '
  )" || return 2
  [ "$keys" != "0" ] || return 1
  [ "$keys" = "1" ] || return 2
  [[ "$HOOK_INPUT" =~ $value_pattern ]] || return 2
  FIELD="${BASH_REMATCH[1]}"
  return 0
}

REQUESTED=""
MODEL_INITIATED=1

if [ "$expect_check_name" -eq 2 ]; then
  REQUESTED="$CHECK_NAME"
else
  # One megabyte is far more than a hook input needs. Line breaks become
  # spaces so the whole input is one line.
  # Input that reaches the limit was cut off, and a cut-off object must not be
  # parsed as if it were whole.
  HOOK_INPUT="$(head -c 1048577 | tr '\n\r' '  ')" || block "the hook input could not be read"
  [ -n "$HOOK_INPUT" ] || block "the hook input is empty; the skill was not verified"
  [ "${#HOOK_INPUT}" -le 1048576 ] ||
    block "the hook input is larger than this gate reads; the skill was not verified"

  json_string_field hook_event_name ||
    block "the hook input does not name its event; the skill was not verified"
  case "$FIELD" in
    PreToolUse)
      json_string_field tool_name ||
        block "the hook input does not name its tool; the skill was not verified"
      # Only the Skill tool loads skill instructions.
      [ "$FIELD" = "Skill" ] || exit 0
      json_string_field skill ||
        block "the Skill call does not name one skill in a readable form"
      REQUESTED="$FIELD"
      ;;
    UserPromptExpansion)
      json_string_field command_name ||
        block "the typed command does not name one command in a readable form"
      REQUESTED="$FIELD"
      MODEL_INITIATED=0
      ;;
    *)
      # Not an event that loads skill instructions.
      exit 0
      ;;
  esac
fi

[ "${#REQUESTED}" -le 400 ] ||
  block "the requested skill name is too long and was refused"
REQUESTED="${REQUESTED#/}"
valid_name "$REQUESTED" ||
  block "the requested skill name has an unexpected form and was refused"

REQUESTED_LEAF="${REQUESTED##*:}"
PLUGIN_REQUEST=0
if [ "$REQUESTED" != "$REQUESTED_LEAF" ]; then
  PLUGIN_REQUEST=1
fi

name_allowed() {
  local name="$1"
  local entry=""
  for entry in ${ALLOWED[@]+"${ALLOWED[@]}"}; do
    if [ "$entry" = "$name" ]; then
      return 0
    fi
    case "$entry" in
      *:\*)
        if [ "${name%%:*}" = "${entry%:\*}" ] && [ "$name" != "${name%%:*}" ]; then
          return 0
        fi
        ;;
    esac
  done
  return 1
}

ALLOWED_NAME=0
if name_allowed "$REQUESTED"; then
  ALLOWED_NAME=1
fi

# ---------------------------------------------------------------------------
# Where skills live. Project level is everything a repository can supply.
# ---------------------------------------------------------------------------
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-${HOME:-/nonexistent}/.claude}"
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"

# Resolve a directory to its physical path, in PHYSICAL. Command substitution
# drops trailing newlines, which would make a directory whose name ends in a
# newline look like its neighbor without one, so a marker is added and
# removed again.
PHYSICAL=""
physical_dir() {
  PHYSICAL="$(cd "$1" 2>/dev/null && pwd -P && printf x)" || return 1
  PHYSICAL="${PHYSICAL%$'\n'x}"
  [ -n "$PHYSICAL" ]
}

# Look at NAME inside the directory PARENT, entering PARENT first. A path
# that is too long to hand to the system in one piece cannot be told apart
# from a missing one by a test on the whole path, and the same directory can
# be reached by a shorter path through a link, so the two steps are taken
# separately and a step that fails is reported, never read as "not there".
#   0  NAME is a directory; its physical path is in PHYSICAL
#   1  NAME is absent, or is not a directory
#   2  PARENT could not be entered, or NAME could not be entered or resolved
resolve_in() {
  local status=0

  PHYSICAL="$(
    cd "$1" 2>/dev/null || exit 2
    [ -d "./$2" ] || exit 1
    cd "./$2" 2>/dev/null || exit 2
    pwd -P 2>/dev/null || exit 2
    printf x
  )" || status="$?"
  if [ "$status" -ne 0 ]; then
    PHYSICAL=""
    [ "$status" -eq 1 ] || status=2
    return "$status"
  fi
  PHYSICAL="${PHYSICAL%$'\n'x}"
  [ -n "$PHYSICAL" ] || return 2
  return 0
}

# Was an entry that a listing just returned impossible to examine? True when
# it is neither a directory, nor any other kind of file, nor a link.
unexaminable() {
  [ ! -d "$1" ] && [ ! -e "$1" ] && [ ! -L "$1" ]
}

# Personal skill directories are an ancestor of any project kept under the
# home directory. They are not project content.
declare -a PERSONAL_PHYSICAL=()
declare -a TRUSTED_ROOTS=()
for root in "$CONFIG_DIR/skills" "${HOME:-/nonexistent}/.claude/skills"; do
  if [ -d "$root" ] && physical_dir "$root"; then
    PERSONAL_PHYSICAL+=("$PHYSICAL")
    TRUSTED_ROOTS+=("$PHYSICAL")
  fi
done
for root in "/Library/Application Support/ClaudeCode/.claude/skills" \
  "/etc/claude-code/.claude/skills" ${EXTRA_ROOTS[@]+"${EXTRA_ROOTS[@]}"}; do
  if [ -d "$root" ] && physical_dir "$root"; then
    TRUSTED_ROOTS+=("$PHYSICAL")
  fi
done

# Project skills directories: those of the working and project directories
# and their parents, and those nested in the tree below the project. The
# nested ones are collected separately so that the search can be repeated.
declare -a ANCESTOR_ROOTS=()
declare -a NESTED_ROOTS=()

# add_project_root LIST PARENT NAME: record NAME inside PARENT as a project
# skills directory when it is one. Returns 2 when it could not be examined.
add_project_root() {
  local known=""

  resolve_in "$2" "$3"
  case "$?" in
    0) ;;
    1) return 0 ;;
    *) return 2 ;;
  esac
  for known in ${PERSONAL_PHYSICAL[@]+"${PERSONAL_PHYSICAL[@]}"} \
    ${TRUSTED_ROOTS[@]+"${TRUSTED_ROOTS[@]}"} \
    ${ANCESTOR_ROOTS[@]+"${ANCESTOR_ROOTS[@]}"} \
    ${NESTED_ROOTS[@]+"${NESTED_ROOTS[@]}"}; do
    [ "$known" != "$PHYSICAL" ] || return 0
  done
  if [ "$1" = "ancestor" ]; then
    ANCESTOR_ROOTS+=("$PHYSICAL")
  else
    NESTED_ROOTS+=("$PHYSICAL")
  fi
  return 0
}

add_project_ancestors() {
  local dir="$1"
  local parent=""

  case "$dir" in
    /*) ;;
    *) return 0 ;;
  esac
  while :; do
    add_project_root ancestor "$dir" ".claude/skills" ||
      block "a project skills directory cannot be opened; no skill was loaded"
    [ "$dir" != "/" ] || break
    parent="${dir%/*}"
    [ -n "$parent" ] || parent="/"
    dir="$parent"
  done
}

case "$PROJECT_DIR" in
  /*) ;;
  *) block "the project directory is not an absolute path; no skill can be verified" ;;
esac
[ -d "$PROJECT_DIR" ] || block "the project directory cannot be opened; no skill can be verified"

# Walk the parents of the working and project directories as they were named
# and as they physically are: entered through a link, the two differ.
add_project_ancestors "$PWD"
add_project_ancestors "$PROJECT_DIR"
for start in "$PWD" "$PROJECT_DIR"; do
  if physical_dir "$start"; then
    add_project_ancestors "$PHYSICAL"
  fi
done

# Skills in a .claude/skills below the start directory load later, when a
# file beside them is first read. Find every .claude entry in the tree, in
# any letter case and whether it is a directory or a link to one. Its skills
# entry is tried by its plain name, so the filesystem applies whatever case
# folding it has, and by an ASCII pattern for filesystems that fold nothing.
# Nothing is pruned: a skills directory under node_modules is as loadable as
# any other. A directory that cannot be listed could hide one, and so could
# an entry that was listed but cannot be examined, so a search that could not
# see everything blocks.
#
# add_claude_entry ENTRY: record the skills directories of one .claude entry.
# Returns 2 when the entry was listed but could not be examined.
add_claude_entry() {
  local entry="$1"
  local skills_entry=""

  add_project_root nested "$entry" skills
  if [ "$?" -ne 0 ]; then
    # A file or a dangling link named .claude holds no skills. Anything else
    # that could not be entered is a directory this script cannot see into.
    if [ -d "$entry" ] || unexaminable "$entry"; then
      return 2
    fi
    return 0
  fi
  for skills_entry in "$entry"/[Ss][Kk][Ii][Ll][Ll][Ss]; do
    [ "${skills_entry##*/}" != "skills" ] || continue
    add_project_root nested "$entry" "${skills_entry##*/}" || return 2
  done
  return 0
}

# One pass over the tree. Sets search_fault to 1 when anything could not be
# read or examined.
search_nested() {
  local claude_entry=""
  local find_status=""

  NESTED_ROOTS=()
  search_fault=0
  while IFS= read -r -d '' claude_entry; do
    case "$claude_entry" in
      /*)
        add_claude_entry "$claude_entry" || search_fault=1
        ;;
      find-status:*)
        find_status="${claude_entry#find-status:}"
        ;;
    esac
  done < <(
    find "$PROJECT_DIR/" ${find_depth[@]+"${find_depth[@]}"} -iname '.claude' -print0 2>/dev/null
    printf 'find-status:%s\0' "$?"
  )
  [ "$find_status" = "0" ] || search_fault=1
}

if [ "$NESTED_DEPTH" != "0" ]; then
  declare -a find_depth=()
  if [ -n "$NESTED_DEPTH" ]; then
    find_depth=(-maxdepth "$((10#$NESTED_DEPTH + 1))")
  fi
  # A tree that is being changed while it is searched, by a build for
  # example, can make one pass fail without anything being hidden. The pass
  # is repeated, and only a fault that is still there the third time blocks.
  search_fault=0
  search_attempt=0
  while :; do
    search_nested
    [ "$search_fault" -ne 0 ] || break
    search_attempt=$((search_attempt + 1))
    [ "$search_attempt" -lt 3 ] ||
      block "part of the project tree could not be read or examined, so skills nested in it could not be checked and no skill was loaded"
  done
fi

declare -a PROJECT_ROOTS=(${ANCESTOR_ROOTS[@]+"${ANCESTOR_ROOTS[@]}"} ${NESTED_ROOTS[@]+"${NESTED_ROOTS[@]}"})

# A plugin skill is requested as PLUGIN:SKILL. Installed plugins sit under
# the plugin cache as MARKETPLACE/PLUGIN/VERSION. That layout is observed,
# not documented, so a plugin skill that cannot be found is refused unless
# its name is allowed.
declare -a PLUGIN_ROOTS=()
if [ "$PLUGIN_REQUEST" -eq 1 ]; then
  for plugin_dir in "$CONFIG_DIR/plugins/cache"/*/"${REQUESTED%%:*}"/*/; do
    if [ -d "$plugin_dir" ] && physical_dir "$plugin_dir"; then
      PLUGIN_ROOTS+=("$PHYSICAL")
    fi
  done
fi

# Print the `name` from a SKILL.md frontmatter, or nothing. Only a regular
# file is read, and only its start: a link to a device or a pipe would never
# end, and a huge file would be read whole.
frontmatter_name() {
  [ -f "$1" ] || return 0
  head -c 65536 "$1" 2>/dev/null | awk '
    NR == 1 {
      line = $0
      sub(/^\357\273\277/, "", line)
      if (line !~ /^---[ \t\r]*$/) exit
      next
    }
    /^---[ \t\r]*$/ { exit }
    /^["\047]?name["\047]?[ \t]*:/ {
      value = $0
      sub(/^["\047]?name["\047]?[ \t]*:[ \t]*/, "", value)
      sub(/[ \t]+#.*$/, "", value)
      sub(/[ \t\r]+$/, "", value)
      gsub(/^["\047]|["\047]$/, "", value)
      print value
      exit
    }
    NR > 400 { exit }
  '
}

# Does a directory hold a skill that answers to WANTED? It must hold a
# SKILL.md, and WANTED must be the directory's name or the name that file
# declares. Letter case is ignored. The file is asked for by its plain name,
# so the filesystem applies whatever folding it has: a listing shows a name
# as it was written, and some spellings open as SKILL.md without looking like
# it. A pattern is tried as well, for filesystems that fold nothing.
answers_to() {
  local wanted="$1"
  local dir="$2"
  local base="${dir##*/}"
  local plain="$dir/SKILL.md"
  local skill_file=""
  local declared=""
  local matched=1
  local -a held=()

  if [ -e "$plain" ] || [ -L "$plain" ]; then
    held+=("$plain")
  fi
  for skill_file in "$dir"/[Ss][Kk][Ii][Ll][Ll].[Mm][Dd]; do
    if [ -e "$skill_file" ] || [ -L "$skill_file" ]; then
      [ "$skill_file" -ef "$plain" ] || held+=("$skill_file")
    fi
  done
  [ "${held[0]+held}" = "held" ] || return 1

  shopt -s nocasematch
  if [[ "$base" == "$wanted" ]]; then
    matched=0
  else
    for skill_file in "${held[@]}"; do
      declared="$(frontmatter_name "$skill_file")"
      if [ -n "$declared" ] && [[ "$declared" == "$wanted" ]]; then
        matched=0
      fi
    done
  fi
  shopt -u nocasematch
  return "$matched"
}

# ---------------------------------------------------------------------------
# Verify. A directory is verified when it is met, so the first failure blocks
# at once however many directories there are.
# ---------------------------------------------------------------------------
declare -a validator_args=(--strict)
if [ -n "$APPROVED_LIST" ]; then
  validator_args=("--approved-manifests=$APPROVED_LIST")
fi

# The reason reaches the model, and a directory name is something a
# repository can choose, so no path is shown unless a person asked for it.
describe_dir() {
  local kind="$1"
  local dir="$2"
  local text="a skill directory outside the project"

  if [ "$kind" = "project" ]; then
    text="a project-level skill directory"
  fi
  if [ "$SHOW_PATHS" -eq 1 ]; then
    if [[ "$dir" =~ ^[A-Za-z0-9._/@+\ -]+$ ]]; then
      text="$text ($dir)"
    else
      text="$text (path has unusual characters)"
    fi
  fi
  printf '%s' "$text"
}

verify_dir() {
  local kind="$1"
  local dir="$2"
  local output=""
  local status=0
  local digest=""
  local where=""

  # Only the validator's report is read. What it or the shell writes to
  # standard error can carry a file name as it is, line breaks included.
  output="$("$BASH" "$VALIDATOR" "${validator_args[@]}" -- "$dir" 2>/dev/null)"
  status="$?"
  [ "$status" -ne 0 ] || return 0

  # The validator's report names files from the bundle. None of it is passed
  # on: the reason below is this script's own wording plus the digest of the
  # manifest, which this script computes itself.
  if [ -f "$dir/MANIFEST.yaml" ] && [ ! -L "$dir/MANIFEST.yaml" ]; then
    digest="$(sha256_hash "$dir/MANIFEST.yaml" 2>/dev/null)" || digest=""
  fi
  where="$(describe_dir "$kind" "$dir")"
  if [[ $'\n'"$output" == *$'\n''ERROR: --approved-manifests '* ]]; then
    block "the approved list could not be used, so no skill can be approved and '$REQUESTED' was not loaded. This is a setup fault for an administrator, not something to work around."
  fi
  if [ "$status" -eq 2 ]; then
    block "'$REQUESTED' was not loaded: $where has no MANIFEST.yaml, so it cannot be verified. This is a policy decision: do not try to load it another way."
  fi
  if [ -n "$APPROVED_LIST" ] && [[ $'\n'"$output" == *$'\n''Approval NOT LISTED '* ]]; then
    if [[ "$digest" =~ ^[a-f0-9]{64}$ ]]; then
      block "'$REQUESTED' was not loaded: $where is not on the approved list (manifest sha256:$digest). Approval belongs to the owner of that list. Do not edit the list, refresh hashes, or try to load the skill another way."
    fi
    block "'$REQUESTED' was not loaded: $where is not on the approved list. Approval belongs to the owner of that list. Do not edit the list, refresh hashes, or try to load the skill another way."
  fi
  block "'$REQUESTED' was not loaded: $where did not pass verification against its manifest. Do not refresh hashes or try to load the skill another way; report the failure."
}

answered=0

# Project level: every directory in a skills directory is a bundle to verify,
# whether or not it looks like a skill. A bundle's manifest covers everything
# beneath it, so nothing deeper needs a separate look. A SKILL.md lying
# directly in the skills directory makes that directory a bundle too. A
# skills directory that cannot be listed could hold anything, so it blocks.
for root in ${PROJECT_ROOTS[@]+"${PROJECT_ROOTS[@]}"}; do
  if [ ! -r "$root" ] || [ ! -x "$root" ]; then
    block "a project skills directory cannot be listed, so its skills could not be checked and no skill was loaded"
  fi
  shopt -s dotglob nullglob
  children=("$root"/*)
  shopt -u dotglob nullglob
  root_is_bundle=0
  # Asked for by its plain name, for spellings that a listing shows
  # differently.
  if [ -e "$root/SKILL.md" ] || [ -L "$root/SKILL.md" ]; then
    root_is_bundle=1
  fi
  for child in ${children[@]+"${children[@]}"}; do
    if [ -d "$child" ]; then
      verify_dir project "$child"
      if [ "$PLUGIN_REQUEST" -eq 0 ] && answers_to "$REQUESTED" "$child"; then
        answered=1
      fi
    elif unexaminable "$child"; then
      # The listing returned it, so it exists, and it may well be a skill
      # directory that opens by another path.
      block "an entry in a project skills directory could not be examined, so it could not be checked and no skill was loaded"
    else
      shopt -s nocasematch
      if [[ "${child##*/}" == "SKILL.md" ]]; then
        root_is_bundle=1
      fi
      shopt -u nocasematch
    fi
  done
  if [ "$root_is_bundle" -eq 1 ]; then
    verify_dir project "$root"
    if [ "$PLUGIN_REQUEST" -eq 0 ] && answers_to "$REQUESTED" "$root"; then
      answered=1
    fi
  fi
done

# Outside the project: only what answers to the requested name. Directories
# are listed, links followed, and each is asked whether it holds a skill of
# that name; looking for files called SKILL.md in a listing would miss a
# spelling that opens under that name without looking like it.
#
# list_dirs ROOT [find options]: every directory under ROOT, then the status
# of the search.
list_dirs() {
  local root="$1"

  shift
  find -L "$root" "$@" -type d -print0 2>/dev/null
  printf 'find-status:%s\0' "$?"
}

# A plain name is looked up in the personal, managed, and extra directories.
# Skills there are found by listing, three levels down at most, and the
# bundle to verify is the directory directly inside the root: its manifest
# covers everything beneath it. A part of such a tree that cannot be listed
# is not a fault here, because nothing in it can be found by listing either,
# and every directory that is listed is asked by name.
check_trusted_entry() {
  local root="$1"
  local entry="$2"
  local relative=""

  answered=1
  [ "$ALLOWED_NAME" -eq 0 ] || return 0
  if [ "$entry" = "$root" ]; then
    verify_dir trusted "$root"
    return 0
  fi
  relative="${entry#"$root"/}"
  verify_dir trusted "$root/${relative%%/*}"
}

if [ "$PLUGIN_REQUEST" -eq 0 ]; then
  for root in ${TRUSTED_ROOTS[@]+"${TRUSTED_ROOTS[@]}"}; do
    while IFS= read -r -d '' entry; do
      case "$entry" in
        /*)
          if answers_to "$REQUESTED" "$entry"; then
            check_trusted_entry "$root" "$entry"
          fi
          ;;
      esac
    done < <(list_dirs "$root" -maxdepth 3)
  done
else
  # A PLUGIN:SKILL name is looked up in that plugin's own directories, all
  # the way down, since a plugin can keep its skills anywhere, and every
  # directory that answers must verify. A plugin's files come from its
  # publisher, and its own manifest can name a directory outright, so a part
  # of the plugin that cannot be listed blocks.
  for root in ${PLUGIN_ROOTS[@]+"${PLUGIN_ROOTS[@]}"}; do
    plugin_status=""
    while IFS= read -r -d '' entry; do
      case "$entry" in
        /*)
          if answers_to "$REQUESTED_LEAF" "$entry"; then
            answered=1
            if [ "$ALLOWED_NAME" -eq 0 ]; then
              verify_dir trusted "$entry"
            fi
          fi
          ;;
        find-status:*)
          plugin_status="${entry#find-status:}"
          ;;
      esac
    done < <(list_dirs "$root")
    if [ "$ALLOWED_NAME" -eq 0 ] && [ "$plugin_status" != "0" ]; then
      block "'$REQUESTED' was not loaded: part of the plugin's directory could not be read, so its skills could not be checked"
    fi
  done
  # The same form of name may also stand for a skill kept in a folder of the
  # personal, managed, or extra directories: FOLDER:SKILL for FOLDER/SKILL.
  nested_path="${REQUESTED//://}"
  for root in ${TRUSTED_ROOTS[@]+"${TRUSTED_ROOTS[@]}"}; do
    if answers_to "$REQUESTED_LEAF" "$root/$nested_path"; then
      check_trusted_entry "$root" "$root/$nested_path"
    fi
  done
fi

if [ "$answered" -eq 0 ] && [ "$ALLOWED_NAME" -eq 0 ] && [ "$MODEL_INITIATED" -eq 1 ]; then
  block "no skill directory was found for '$REQUESTED' in the places this gate searches, so it could not be verified and was not loaded. This is a policy decision: do not try to load it another way."
fi

exit 0
