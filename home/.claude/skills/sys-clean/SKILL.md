---
name: sys-clean
description: Use when Jason says "sys clean", says his Mac is slow, hot, loud, swapping, out of memory or out of disk, asks what is eating CPU, RAM or disk, asks to clean up or optimize his machine, or when an agent finds the machine near the 95% capacity limit before heavy work. Also use routine 1 alone when an agent finds an apparently idle dev process, or a dev service holding memory it grew while idle. A full run measures the machine (the disk with dust), runs the daily disk clean now, empties the Trash, then the routines that need judgment (idle dev processes, background apps, what the daily clean can't reach), and measures again.
---

# Sys clean

Jason will not run maintenance tasks himself. This skill is how his Mac gets
looked after. For a full sys-clean, measure the machine, run the applicable
routines below, and report what each one freed. Each routine has its own owner
and policy; this skill only composes them.

## The daily disk clean

MeOS runs `meos-sys-clean` at 04:30 every day (launchd
`com.jasonkuhrt.meos-sys-clean`), and every hour while the disk has under
50 GB free (`com.jasonkuhrt.meos-sys-clean-short`, `run --when-short`): on
2026-11-08 Go's cache grew from nothing to 77 GB between one morning's run and
midnight. The daily clean's thresholds and step order live in `POLICY` and
`steps()` in `~/projects/jasonkuhrt/mac-ops/src/sys-clean/clean.ts` (consumed by
`~/meos/.machinery/code/lib/sys-clean/`).

- Run it now: `just sys-clean` in `~/meos`. One run at a time; a second fails at once.
- Log: `~/Library/Logs/meos-sys-clean/run.log`, one line per step with what it freed.
- When a daily step fails, check its entry in `run.log`. The daily clean reuses an open repair task or attempts to file one under `sys-clean:<step>`. If the current failure names a `git-cleanup` journal, follow that skill's repair workflow with the named journal.

**Reference clones keep the fewest heads.** Heads are grouped by their
origin (`owner/repo`):

- A pure reference keeps one clone: the one named after the repository, else
  the one with the newest commit. Version and dated copies and worktrees of the
  same upstream are extra; `git worktree add <path> <tag>` from the kept clone
  brings a version back.
- A fork (a `jasonkuhrt/` remote) keeps its clones; its worktrees are extra.
  Removing one keeps its branch in the clone, so `git worktree add` restores it.
- The `verdict` function in `clean.ts` determines which extra heads stay.
  Before removing a selected head, the daily clean saves any tracked and
  nonignored changes.
  - **A worktree:** its changes, and any commits no branch holds, become a
    commit whose parent is its HEAD, on
    `refs/sys-clean/preserved/<name>/<time>` in its clone, which stays. To
    restore: `git worktree add <path> <ref>`, then `git reset HEAD~1` in it.
  - **A clone** on a commit its origin has: re-cloneable, so it goes. Any
    changes are saved first to
    `~/.local/state/meos-sys-clean/preserved/<name>/<time>.patch`: one
    `deleted: <path>` line per deleted file, then a patch of everything else,
    headed by the restore command.
  - The save starts from the checkout's own index, so files a sparse checkout
    skips aren't recorded as deletions. It is checked to hold every file
    `.gitignore` doesn't exclude before anything is deleted, and it never
    overwrites an earlier save. Ignored files (`node_modules`, a local `.env`)
    go with the folder.
  - Read-only folders, such as a Go module cache inside a worktree, are made
    writable before deleting.
- "Last used" is write time. Read time (atime) is useless here: something
  reads every clone at once now and then, and on 2026-11-02 11 of 58 sampled
  clones were last read in the same hour.

Why it exists: on 2026-11-07 the 1 TB disk reached 2.6 GB free three times in a
week. Go's cache had grown to 65 GB in 4 days (Go only trims entries unused for
5 days, and has no size cap), Heartbeat had 71 worktrees, three idle Rust
`target/` folders held 26 GB, and 242 of the pnpm store's 317 registered
projects no longer existed.

## 1. Measure

Run these instant checks first and keep the numbers for the before-and-after:

```bash
sysctl -n hw.ncpu hw.memsize; sysctl vm.loadavg vm.swapusage
memory_pressure | tail -1
ps -Ao pcpu,pmem,rss,comm -r | head -20
df -h /System/Volumes/Data /System/Volumes/VM
tail -30 ~/Library/Logs/meos-sys-clean/run.log
```

Before starting any full-volume walk, check the known high-churn culprits with
instant metadata commands (no recursive `du` or `find` over millions of inodes):

- `ls -ldh ~/.t3/userdata/*-tmp/*/run-*/node-compile-cache/*` (T3 per-run
  `TMPDIR` compile caches can hit the 65,535-entry APFS link cap in hours)
- `ls -lh ~/projects/heartbeat-chat/Heartbeat/.git/objects/pack/tmp_pack_*`
- `git -C ~/projects/heartbeat-chat/Heartbeat worktree list --porcelain`
  (count worktrees, detached heads, and locked clove clones)
- `clove status` and `clove trash`
- `go env GOCACHE` (standing policy caps it at 20 GB; clearing it frees ~20 GB
  instantly during an emergency)

Group memory by process family (node, chrome, claude, codex/chatgpt, other),
summing `ps -Ao rss,comm` by name. Group node by worktree: map each pid's cwd
(`lsof -a -p <pid> -d cwd -Fn`) to its git worktree root, separating live
`vpp prove` / `mac-queue` jobs from idle orphans.

For full disk attribution, map `/System/Volumes/Data` with `dust` (Homebrew,
installed) only when space is still unexplained after checking the known
culprits above—never block an emergency cleanup (<10 GB free) behind a full
volume walk, and never run overlapping `dust`, `du`, and `find` scans on a
loaded machine (21M+ inodes can take >10 minutes under high load):

```bash
dust -x -p -b -d 3 -n 70 /System/Volumes/Data 2>/dev/null
```

When `dust` runs, show it as one table of the buckets that matter, grouped by
what they are (code and agents, games, macOS and apps, Jason's files, Trash),
each with GB.

- What a delete freed is the change in `df`, never `dust` or `du`: APFS
  clones and pnpm's hard links count the same bytes in several places. On
  2026-11-07 `dust` summed to 915 GB on a volume using 825 GB.
- Other sessions clean too. Read `df` again right before acting; on
  2026-11-07 another session emptied the Go cache while this one measured it.

Open with the verdict: which resource is short and by how much.

- CPU is short when load is above the core count.
- Memory is short when swap use is above half, or free memory is under 20%.
- Disk is short when less than 50 GB is free.

## 2. Routines, in this order

The order matters: processes hold worktrees open, so they go first.

1. **Idle dev processes and services.** Clean one as soon as you find it and
   verify it is idle, with no ask and no full sys-clean. Idle means no live
   agent session in any harness owns it and its worktree shows no recent file
   changes. Check Claude sessions with `mcp__ccd_session_mgmt__list_sessions`,
   and the process's parent chain for Codex, Antigravity and T3 Code. Never
   touch a worktree with a running session.
   - Orphaned node, Playwright Chromium, Maple and Alchemy processes: send
     `kill` (TERM) first, and `kill -9` only to a process still alive after 10
     seconds.
   - A dev service a LaunchAgent keeps running whose memory grew while it sat
     idle: once no job or client is using it, restart it
     (`launchctl kickstart -k gui/$UID/<label>`) and check it answers. Docling
     Serve takes new attachments from Docbank at any hour: restart it only
     when `~/.local/state/docling-serve/leases/` is empty and the end of its
     `serve.log` shows no conversion running, then check
     `curl -sf http://127.0.0.1:5001/health`.
2. **The daily disk clean, now:** `just sys-clean` in `~/meos`. Its policy is
   standing; it needs no OK.
3. **Empty the Trash** when disk is short: `find ~/.Trash -mindepth 1 -maxdepth
   1 -exec rm -rf {} +`. If macOS denies the shell access, use Finder's Empty
   Trash when it can complete the authorized cleanup. If Jason needs to act,
   give him the one-line command to run from a terminal with Trash access. If a
   specific item requires administrator access, identify the item and give him
   the one-line command for that item.
4. **What the daily clean skips or can't reach.**
   - A worktrees step it skipped because the primary checkout is in use:
     the `git-cleanup` skill by hand, once that session is done.
   - Detached worktrees (`git-cleanup` only sweeps branches): preserve any
     unreachable HEAD commit to `refs/sys-clean/preserved/<name>/<time>`, and
     remove clean old detached worktrees.
   - Unmounted clove clones (`git-cleanup` keeps them so uninspected changes
     aren't lost): mount with `clove path <name>` or remove clean merged ones
     with `clove rm <name>` and `clove trash empty`.
   - A reference head the daily clean couldn't save or remove (its log says
     `failed:`): fix the step in `~/projects/jasonkuhrt/mac-ops/src/sys-clean/`
     and run it again. Never leave a head that could be saved and removed, and
     never defer one because disk isn't short.
   - Non-git scratch and dated umbrella folders under `~/repo-references` (such
     as `mktemp` `*.XXXXXX` evidence dirs or multi-clone dated folders that
     `referenceClones` skips because they have no top-level `.git`): verify no
     unpreserved local work inside, then remove.
   - Abandoned alternate `$HOME` directories (`~/.agy-*`, etc.) whose hidden
     `Library/Caches/` (such as a 20 GB `go-build` cache) bypass `clean.ts`:
     verify no running process uses them before removing.
   - Legacy Codex worktrees under `~/.codex/worktrees/` (outside
     `worktreeRepositories`): verify clean and pushed (`git status`, `git log
     --branches --not --remotes`) before removing; preserve any unpushed work
     first.
   - Bloated `~/.cache/heartbeat/local/Local-mysql-*` data directories and old
     `~/.codex/worktree-cleanup/ignored-archives`: reset an idle local test DB
     only when its `leases/` has no live PIDs; flag old ignored-archives when
     disk is short.
   - Other repositories with many worktrees: the `git-cleanup` skill.
5. **Background apps.** These are helpers using more than 10% CPU with nothing
   visible to show for it, such as updater agents. Quitting an app is his to do: name it.

Jason's data, never deleted; name it with its size when disk is short:
Steam and CrossOver games (Death Stranding is 72 GB), OrbStack's Docker data (pruning needs OrbStack
running), pre-upgrade copies under `~/.local/state/tooling-upgrades/`,
`~/.local/state/msgvault-backups`, Claude, Codex, and T3/Antigravity transcripts
(`~/.claude/projects`, `~/.codex/archived_sessions`, `~/.t3/userdata/providers`,
`~/.t3/userdata/statev2.sqlite`), Downloads and Pictures.

Already settled, and not to be raised again:

- Spotlight is off (`scripts/sync-sudo.sh` in dotfiles).
- Caffeine and sleep prevention are on purpose.
- Codex Computer Use stays running: he uses it.
- The Dropbox, Google and Steam updater LaunchAgents are disabled
  (`launchctl disable gui/$UID/<label>`).

## 3. Act, then show

Routines 1 to 4 clean dev things and run without asking: routine 2 under its
standing policy, routine 3 only when disk is short, and routine 4's removals
after the preservation it describes. Name each app from routine 5 with what it
holds; quitting it is his.

- Bad: naming an idle Docling Serve holding 3.7 GB as one of "his apps" and
  leaving it.
- Good: checking that its consumers are idle, restarting it, and reporting
  what that freed.

Measure before and after, and show one table: each thing cleaned, its routine,
and what it freed. Give a process's footprint and its resident memory
separately: a footprint counts swapped and compressed pages, while resident
memory and the file cache are what other programs can use. When memory
prompted the clean, report the change in swap and in reclaimable memory.

Never change a system setting, run sudo, or quit an app he is using. Name it
and let him do it.
