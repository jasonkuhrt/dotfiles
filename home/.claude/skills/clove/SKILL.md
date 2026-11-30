---
name: clove
description: Use copy-on-write git worktrees (clove clones) in repos clove manages instead of git worktree add.
---

# clove: copy-on-write git worktrees

clove makes a ready worktree (a "clone") of a repo in about a second, with
dependencies installed and the dev environment set up, by copying a
prepared "golden image" instead of checking out and installing again.

## When to use it

In a repo clove manages (`clove repos` lists them; `clove status` in the repo
says so), use a clone wherever you would use `git worktree add`: a separate
branch to work on, a PR to review or test, parallel work next to another
agent. Never `git worktree add` there. In other repos, clove isn't set up;
use git as usual.

## Make one

    clove new <branch> --json      # prints {"path": ..., "branch": ...}
    clove new pr:123 --json        # check out pull request #123
    clove new -b origin/main x     # new branch x from a given start point

A missing branch is created from the base (usually origin/main). Work in the
printed `path` like any git worktree: edit, commit, push, open PRs. Clones
are named after the branch, with `/` turned into `-`.

## Work in it

    clove path <clone>             # its path, mounting it if needed
    clove run <clone> -- <cmd>     # run a command there, in its dev environment
    clove env [clone] --json       # CLOVE_CLONE, CLOVE_PORT_OFFSET (dev server ports), ...
    clove setup                    # after a pull/rebase changed lockfiles: reinstall what changed
    clove ls --json                # clones with branch, changes, PR state
    clove stats --json             # how long clones take, and which step took it
    clove diff <clone> --stat      # what it changed against the base (--json: per file and package)
    clove rename <clone> <name>    # rename it; the branch follows if named after it and unpushed

`clove cd <clone>` only works in an interactive shell with clove's shell
integration; use `clove path` from scripts and agents.

Renaming moves the clone's folder, so its path changes: use the `path` that
`clove rename --json` prints. It refuses while a process (a shell, editor,
dev server or another agent) works in the clone; only rename a clone you
made, and don't pass `--force` unless the user asked. `--keep-branch` leaves
the branch alone; `--branch <b>` renames it even if it was pushed.

A clone has the dependencies of the projects clove warms. If a nested
project (its own lockfile, outside the root workspace) has no
`node_modules`, `clove status` or `clove doctor` names it; install it in the
clone as usual (`cd <dir> && pnpm install`) and tell the user it could be
warmed with `nested_installs` or an `[[add_step]]`.

## Bring it up to date

    clove update [clone]           # fetch the base, rebase onto it, rerun changed setup steps
    clove update --merge           # merge the base instead (default: the update.strategy setting)
    clove update --autostash       # with uncommitted changes: set them aside, reapply after

Without `--autostash`, uncommitted changes are refused. On conflicts it
stops in git's usual rebase or merge state, lists the files (`--json`:
`files`) and exits 1. Fix them, `git add` them, then
`clove update --continue`; `clove update --abort` puts the branch back. After
rebasing a branch that was pushed, push with `git push --force-with-lease`.
`clove update --resolve` hands conflicts to another agent for a person at a
terminal; as an agent, resolve them yourself.

## Remove it

    clove rm <clone>               # unmount it into the trash; branch too, unless unpushed
    clove rm --keep-branch <clone> # keep the branch either way
    clove restore <clone>          # bring it back from the trash, files as they were
    clove trash                    # what the trash holds; `clove trash empty` deletes it

Only remove clones you made in this session. Others may belong to the user
or to another agent. `clove rm` refuses uncommitted changes; if a process
still uses the clone it is removed as soon as nothing does. Don't pass
`--force` unless the user asked to discard changes. A removed clone stays in
the trash for `trash.keep` (7 days by default); don't `--purge` or empty
the trash unless the user asked.

`clove sessions <clone>` lists the agent sessions (Claude Code, Codex, pi,
Antigravity) that made a clone, ran in it or on its branch: a quick way to
learn what a clone is for. `clove sessions show <id>` prints one's
conversation. Don't `clove sessions resume` a session unless asked.

`clove ps <clone>` lists what uses a clone (pid, program, the app it runs
in, ports). Don't stop processes you didn't start (`--stop`) unless asked.

## Pull requests that need attention

    clove prs --json               # PRs of this repo's clones (--all: every repo)

Each entry has the clone, the PR number, url and `state` (open, merged,
closed), `attention` (failing
checks by job name, review asking for changes, unresolved review threads,
merge conflicts; null when all is well) and the agent session linked to the
clone. When you work on a clone's PR, run it before you say the PR is ready
and after you push. It reads what clove last fetched from GitHub; the background
service fetches every minute, so a push shows within a minute or two.

Claude Code and Pi are told on their own: on the next prompt or tool call
after something changes, a line like "clove: PR #42 for this clone needs
attention: CI failing in rust-linux" lands in the context. Fix what it
names, or tell the user why not. Clones your session made with `clove new`
count too, wherever you work from. When such a PR is merged or closed you
are told once ("clove: PR #42 for clone feat-x was merged"), even after
clove removed the clone: stop asking anyone to merge it.

## Merged PRs and missing clones

`clove prune` lists clones whose PR merged and removes them on confirmation
(`--apply` skips it). It touches every clone of the repo, so run it only
when the user asks.

With `prune.auto` on (`clove config get prune.auto`), clove's background
service removes merged clones by itself, but only when they are clean, have
nothing after the merged commit, nothing has them open, and git has been
quiet in them for an hour. If a clone you used is gone:

    clove log                      # what was removed, when, by what, why
    clove log --json               # includes the command to restore the branch

Commands on a removed clone also say who removed it and how to get the
branch back.

## Checkpoints and forks (experimental)

    clove checkpoint <clone> [name]   # freeze files (ignored too), index, HEAD in ~0.1s
    clove checkpoints <clone>         # list them, with the disk each one holds
    clove rewind <clone> [name]       # put one back (~1.5s); undo: `clove rewind <clone> before-rewind`
    clove fork <clone> a b c          # new clones of its current state, uncommitted work included

## Other commands

    clove status                  # golden image age, clones, disk use
    clove refresh                  # rebuild the golden image now (the service does it on its own)
    clove adopt <path>             # turn a plain git worktree into a clone, uncommitted changes too
    clove mount / clove unmount    # after a reboot the service remounts clones at login
    clove gc                       # leftovers from interrupted operations
    clove doctor                   # machine and repo checks
    clove config                   # settings and the files they come from
    clove init / clove deinit      # set a repo up, or remove clove from it (ask the user first)

Every command takes `--json`. Output for people goes to stderr; with
`--json`, stdout carries only JSON.
