# Enforce verification before a skill loads (Claude Code sample)

Skill Provenance tells an agent how to verify a skill. An agent can skip
that, and by the time it reads the advice the skill's instructions may
already be in its context. This sample moves the check into the harness:
Claude Code runs a hook before a skill's instructions load, and the hook
blocks the load unless the skill verifies.

It is a sample, not a product. Read [Scope](#scope) and
[How it was tested](#how-it-was-tested), and review it against your own
requirements before relying on it.

## Files

| File | Purpose |
|---|---|
| `skill-gate.sh` | The hook. Bash, env, awk, find, head, and tr only. Exit 0 allows the load, exit 2 blocks it with a reason. Every error exits 2. |
| `settings.sample.json` | Hook entries for your own `~/.claude/settings.json`, for personal use. |
| `managed-settings.sample.json` | The same entries for managed settings, with `allowManagedHooksOnly` so users and repositories cannot remove them, and deny rules for the approved list and the validator. Use this one to enforce the check. |

## What the hook checks

On every gated event:

1. Every directory inside a project-level skills directory must verify as
   a bundle, whether or not it holds a `SKILL.md`. Project level means
   `.claude/skills` in the working directory, in each parent, and anywhere
   in the tree below the project, in any letter case, and also when
   `.claude` or `skills` is itself a symlink.
   Project files are what a repository or pull request controls. Claude
   Code does not tell a hook which directory answers to a name, so one
   unverified directory there blocks every skill load in that project until
   it is removed or approved.
2. Every skill outside the project that answers to the requested name must
   verify. A skill answers by its directory name or by the `name` in its
   `SKILL.md`. A plain name is looked up in the personal skills directory,
   the managed skills directory, and any `--skill-root` you add, and the
   bundle verified is the directory directly inside that root. A
   `PLUGIN:SKILL` name is looked up in that plugin's directories in the
   plugin cache, all the way down, and every directory there that answers
   must verify. A part of the plugin that cannot be listed blocks. The same
   form of name is also tried as `FOLDER/SKILL` in the personal, managed,
   and extra directories.
3. When the model asks for a skill, some directory must answer to the name.
   A typed command with no skill directory is let through, because a custom
   command is not a skill bundle.

"Verify" means the trusted validator passes with `--approved-manifests`, so
the manifest digest must be on your approved list. Without
`--approved-manifests` the hook runs `--strict` only, which checks integrity
and not approval. Use the approved list.

The reason for a block is the hook's own wording plus the requested name
and the manifest digest, which the hook computes itself. No file name,
directory name, or path is passed on: those are text a publisher or
repository chose, and the model reads the reason. `--show-paths` adds the
directory for a person working at a terminal.

## Set it up

Put a copy of this repository's release where users and repositories cannot
write to it. The samples assume `/opt/skill-provenance`. Keep the approved
list somewhere equally protected; the samples assume
`/etc/skill-provenance/approved-manifests.txt`. See "Require approval, not
only consistency" in the repository README for the list format and how a
skill gets approved.

Check the copied validator against the published ledger before trusting it:

Literal
```shell
shasum -a 256 /opt/skill-provenance/skill-provenance/validate.sh
```

Literal
```shell
curl -fsS --proto '=https' https://skillprovenance.dev/validator-releases.txt
```

Add `--validator-sha256=` with that digest to the hook's `args` if you want
the hook to refuse a validator that changes later.

To enforce the check, on one machine or across an organization, install
`managed-settings.sample.json` as managed settings. Managed hooks stay in
place whatever a user's or a repository's settings say, and
`allowManagedHooksOnly` stops other hooks from being added. Managed settings
live at:

| System | Path |
|---|---|
| macOS | `/Library/Application Support/ClaudeCode/managed-settings.json` |
| Linux and WSL | `/etc/claude-code/managed-settings.json` |
| Windows | `C:\Program Files\ClaudeCode\managed-settings.json` |

`settings.sample.json` is for your own `~/.claude/settings.json`, as a check
for yourself in projects you trust. It is not the form to use for
enforcement.

### Requirements

- Claude Code 2.1.295 or later. Both hook entries carry
  `"onFailure": "block"`, which makes a hook that times out or fails block
  the load, and that key first appears in 2.1.295. The sample was run on
  2.1.332.
- `/bin/bash` and `/usr/bin/env` at those paths, and the tools the validator
  uses (`awk`, `find`, `shasum` or `sha256sum`, `mktemp`) in `/usr/bin` or
  `/bin`. Bash 3.2 or later.
- The hook entries as shipped: started as `/bin/bash -p` with an `args`
  list. See [How the hook is started](#how-the-hook-is-started).

### Protect the list and the validator

The approved list is the approval, and the validator is what judges. Both
must be out of reach of the agent and of the person running it.

The control is file ownership. Keep both under a directory that only an
administrator can write to, and readable by everyone:

Literal
```shell
sudo chown -R root /etc/skill-provenance /opt/skill-provenance
```

Literal
```shell
sudo chmod -R go-w /etc/skill-provenance /opt/skill-provenance
```

`managed-settings.sample.json` adds two deny rules as a second layer:
`Edit(//etc/skill-provenance/**)` and `Edit(//opt/skill-provenance/**)`. The
double slash makes the path absolute. An `Edit` rule covers every built-in
tool that edits files, and a deny rule in managed settings cannot be
overridden by a user or project allow rule. Use the rules with file
ownership, not in place of it.

### How the hook is started

Two entries are needed because a skill loads in two ways. When the model
asks for a skill, Claude Code runs `PreToolUse` for the `Skill` tool. When a
person types `/name`, it runs `UserPromptExpansion` instead, and
`PreToolUse` does not run.

Both entries start the script as `/bin/bash -p` with an `args` list. Keep
both parts:

- **`args` means no shell.** With an `args` list, Claude Code starts the
  program directly instead of handing a command line to a shell.
- **`-p` is Bash's privileged mode.** It ignores shell options, startup
  files, and exported functions that arrive through the environment. The
  script refuses to decide when it is not in privileged mode.

The script then starts itself again with an environment it built: a fixed
`PATH` of `/usr/bin:/bin`, plus `HOME`, `CLAUDE_CONFIG_DIR`,
`CLAUDE_PROJECT_DIR`, `TMPDIR`, and `PWD` as it received them. The
validator and every tool it runs see only those.

Try a decision by hand before you rely on it:

Customize

Replace: SKILL_NAME -> a skill name as you would invoke it, such as `my-skill` or `my-plugin:my-skill`
```shell
/opt/skill-provenance/examples/claude-code/skill-gate.sh --validator=/opt/skill-provenance/skill-provenance/validate.sh --approved-manifests=/etc/skill-provenance/approved-manifests.txt --show-paths --check SKILL_NAME; echo "exit $?"
```

`exit 0` means the skill would load. `exit 2` means it would be blocked, and
the line above it says why.

## If you use the Skill Provenance plugin

The plugin's own skills, `skill-provenance:validate`, `:open`, `:close`,
`:handoff`, and `:bootstrap`, ship without manifests, so this hook blocks
them. That includes `validate`, which is the skill an agent would use to
check another skill. To let them load, add one entry to the `args` list of
both hooks:

Literal
```text
"--allow-unverified=skill-provenance:*"
```

The option allows by plugin name: every skill of a plugin named
`skill-provenance` loads without being verified. Use it where managed
settings restrict which plugins and marketplaces a session may install.
Project skills are still all verified.

## Options

All settings are options, each one an entry in the hook's `args` list,
never environment variables. The list sits in settings an administrator can
lock. An option given with an empty value, or a single-value option given
twice, blocks every skill.

| Option | Meaning |
|---|---|
| `--validator=PATH` | Trusted `validate.sh`. Required, absolute. |
| `--validator-sha256=HEX` | Block everything unless the validator has this SHA-256. |
| `--approved-manifests=FILE` | Absolute path of the approved list. |
| `--skill-root=DIR` | Another directory that holds skill directories and that you control, such as the `.claude/skills` of a directory passed to Claude Code with `--add-dir`. Repeatable. |
| `--allow-unverified=NAME` | Allow this exact name without verifying copies outside the project. For built-in skills, which have no directory to verify, and for plugins you govern through marketplace policy. `PLUGIN:*` allows every skill of one plugin. Repeatable. Project skills are still all verified. |
| `--nested-depth=N` | Look for nested `.claude` directories only N levels below the project directory. The default is the whole tree, and the default is the setting to use. 0 turns the search off. |
| `--show-paths` | Name directories in the reason. Leave it out of a hook's `args`. |
| `--check NAME` | Decide for one name by hand. Add `--show-paths` to see which directory failed. |

Run by hand, the script file starts itself in privileged mode through its
first line. Started as `bash skill-gate.sh` it refuses; use `bash -p`.

## Scope

The sample is written for one job: before Claude Code loads a skill's
instructions through the `Skill` tool or a typed `/name`, check that the
skill directories that could answer are bundles on your approved list.

- **Harness.** Claude Code. The same shape, a blocking pre-load hook that
  runs a trusted validator against an approved list, applies wherever a
  harness offers one.
- **Events.** `PreToolUse` for the `Skill` tool and `UserPromptExpansion`.
- **Places searched.** Project-level skills directories as described above,
  the personal and managed skills directories, the plugin cache for
  `PLUGIN:SKILL` names, and every `--skill-root`.
- **What a pass means.** The validator passed for those directories against
  your list. It is a statement about integrity and approval, not a review of
  what a skill does.
- **Names.** A skill name is one to three parts joined by `:`, each made of
  letters, digits, `.`, `_`, and `-`. Any other name is refused.

### What was observed about Claude Code

Claude Code documents the hook events but not every field. These were
observed on Claude Code 2.1.332 on 2026-12-03 and 2026-12-04 and are what
the hook relies on:

- A model-initiated load arrives as `hook_event_name: "PreToolUse"`,
  `tool_name: "Skill"`, with the name in `tool_input.skill`.
- A typed `/name` arrives as `hook_event_name: "UserPromptExpansion"` with
  the name in `command_name`.
- Installed plugins sit under `plugins/cache/MARKETPLACE/PLUGIN/VERSION` in
  the Claude configuration directory.
- A hook with an `args` list is started without a shell.

If a later version changes the input, the hook cannot read the name and
blocks.

### Behavior to expect

- **Everything in a project skills directory must be an approved bundle.**
  A folder of shared notes there blocks all skill loads. So does a stray
  file inside an approved bundle, such as the `.DS_Store` that Finder
  creates. A `.claude/skills` directory in any parent of the project counts.
- **What cannot be examined blocks.** A directory in the project that
  cannot be listed, a `.claude` directory or skill directory whose path is
  too long for the system to open, and a part of a plugin that cannot be
  listed all block.
- **A tree that is changing.** A search that fails while the tree is being
  changed, during a build for example, is tried three times before it
  blocks.
- **Old plugin versions.** An older, unapproved version of a plugin left in
  the plugin cache blocks that plugin's skills.
- **Cost.** Every gated event verifies every project skill again and walks
  the project tree for nested `.claude` directories. On one machine a load
  took about 1.5 seconds with 123 personal skills and no project skill.
  Each project bundle adds about 75 milliseconds. A plugin's whole directory
  is listed for each of its skills. A hook that reaches its timeout blocks.

## How it was tested

- **Regression suite.** `.github/scripts/test-skill-gate.sh` runs the hook
  against hand-written hook input in the observed shape, and checks the two
  settings samples. It calls no model. It runs in CI on Ubuntu and on macOS
  with the system Bash 3.2, and was run locally on macOS under Bash 5.3 and
  3.2 and on Ubuntu 24.04 in a container, as an unprivileged user on a
  case-sensitive filesystem.
- **Adversarial passes.** Three independent passes attacked the hook with
  repository content, hook input, and the environment as the attacker's
  tools. Every finding was reproduced, fixed, and given a regression test:
  - First pass: a directory name ending in a newline, nested
    `.claude/skills` in another letter case, behind a symlink, deeper than
    the search went, or under `node_modules`, and a `SKILL.md` linked to a
    device that never finished reading.
  - Second pass: a `skills` directory spelled with a character the
    filesystem folds to an ASCII letter, directories that can be entered
    but not listed, a depth option with a leading zero, and a session
    entered through a link.
  - Third pass: a skill directory whose real path is longer than the system
    opens in one piece while a link gives it a short one, a `SKILL.md` under
    a folded spelling or in an unlistable directory outside the project, an
    approved copy inside a plugin standing in for the directory that would
    load, an environment that changed how the shell ran the script, an
    empty option value, and validator output on standard error reaching the
    block reason.
- **Deliberate weakenings.** Each protection was removed in turn to confirm
  that a test fails. Of 45 weakenings of the hook and of the validator
  change that came with it, 44 are caught on macOS under both Bash versions
  and 43 on Ubuntu 24.04. The one not caught on either is the repeat of a
  failed search, which has no deterministic test. The other on Linux is a
  case that exists only where the filesystem folds names, and is covered on
  macOS.
- **On Claude Code.** With these samples installed on Claude Code 2.1.332,
  an approved skill loaded by both routes, and a skill that was edited and
  had its manifest refreshed was blocked by both. The same held when the
  hook's environment carried shell options, a startup file, a search path,
  and a function named after a tool the hook uses.
