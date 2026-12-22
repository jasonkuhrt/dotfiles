# Architecture Decision Records

This document captures the "why" behind major architectural choices in this dotfiles system.

---

## Decision 1: Abbreviations Over Aliases for Command Renames

**Context:**
Shell aliases hide the actual command from history and from other people reading your terminal. When you type `g st` and it runs `git status`, your history shows `g st` — useless for copy-pasting or sharing.

**Decision:**
Use Fish abbreviations (`abbr`) for simple command renames. Reserve aliases for commands with baked-in flags/args.

**Implementation:**
```fish
# abbr: expands in-place, history shows real command
abbr -a g git        # type "g st" → expands to "git status" → history: "git status"
abbr -a ls lsd
abbr -a cat bat

# alias: for commands with flags (no equivalent as abbr)
alias px="pnpm --silent"
alias cal='cal -3'
```

**Rationale:**
- History is searchable and shareable
- Muscle memory still works (type short form)
- Visible expansion teaches the full command
- Aliases reserved for cases where abbreviation expansion would be wrong (`px test` should NOT expand to `pnpm --silent test` visually — the `--silent` is implementation detail)

Source: `config.fish`, "Abbreviations & Aliases"

---

## Decision 2: Modern Unix Replacements via Abbreviations

**Decision:**
Map classic commands to modern replacements using abbreviations, only in interactive mode.

**Implementation:**
```fish
abbr -a ls lsd       # ls with icons, git integration
abbr -a cat bat      # syntax highlighting, paging
abbr -a grep rg      # ripgrep (fast, .gitignore-aware)
abbr -a find 'fd --hyperlink auto'
abbr -a top btm      # bottom (graphical resource monitor)
abbr -a du dust      # disk usage with visual bars
abbr -a df duf       # disk free with color
abbr -a ps procs     # process viewer with tree
abbr -a sed sd       # simpler regex syntax
abbr -a dig doggo    # DNS with color
abbr -a ping gping   # graphical ping
abbr -a diff difft   # structural diff (understands syntax)
abbr -a vim nvim
```

**Rationale:**
- Abbreviations only expand in interactive shells — scripts calling `ls` or `grep` are unaffected
- Visible expansion teaches you what's actually running

**Trade-offs:**
- Must install all replacement tools (handled by Brewfile)
- Occasional behavior differences from classic tools (e.g., `fd` excludes gitignored files by default)

Source: `config.fish`, "Modern Unix replacements"

---

## Decision 6: pnpm for Node Version Management

**Decision:**
Use pnpm as both package manager and Node version manager, installed the way pnpm documents. npm for
global CLI tools.

**Implementation:**
```
Bootstrap: pnpm standalone installer -> pnpm runtime set node lts -g -> npm globals
Runtime:   ~/.local/bin -> npm globals -> ~/Library/pnpm/bin (pnpm, node) -> Homebrew
```

**Rationale (documented in [docs/node-setup.md](docs/node-setup.md)):**
- pnpm already manages packages; `pnpm runtime set node lts -g` replaces a dedicated version manager
- pnpm 12 is a native executable that needs no Node.js, so installing it has no bootstrap dependency
- npm globals install to `~/.npm-global` independent of node version — changing node doesn't break global tools
- npx checks npm's global dir, so using npm (not pnpm) for globals preserves npx fallback

**Trade-offs:**
- pnpm's node runtimes ship without npm (since pnpm 11), so a fresh machine takes its first npm from
  Homebrew's node, which is why `brew "node"` stays

**History:**
- 2026-09-13 — corepack removed. It owned the `pnpm`, `pnpx`, `yarn` and `yarnpkg` shims in
  `~/.npm-global/bin`, ahead of Homebrew on PATH, so the pnpm in use (12.4.1) came from corepack while
  the Homebrew formula this repo declared sat unused at 11.8.0.
- 2026-09-14 — pnpm moved off Homebrew to its standalone installer; pnpm's installation docs do not
  describe Homebrew at all. `pnpm env use`, deprecated in pnpm 12, became `pnpm runtime set`. The old
  layout had left a `node` symlink at the top of `~/Library/pnpm`, and with that directory on PATH it
  shadowed the runtime shim in `~/Library/pnpm/bin` — invoked through it, `node --version` printed
  pnpm's version. Only `~/Library/pnpm/bin` is on PATH now.
- Earlier, fnm was tried and abandoned — "the official suggestion doesn't work in Fish for some reason"
  ([fnm#356](https://github.com/Schniz/fnm/issues/356#issuecomment-1010816655)).

---

## Decision 9: Native Terminal and Agent Features Over Repo-Owned Glue

**Context:**
A year of accreted helpers duplicated features cmux, Claude Code and Codex now ship themselves. The
glue cost more than it bought: it had to be maintained, it hid upstream behavior, and one piece of it
(the cmux/zmx bridge) actively disabled cmux's own shell integration.

**Decision:**
Use what the tools ship. Write glue only for a capability they genuinely lack, and record the gap here
so it can be dropped when upstream fills it.

**Implementation:**
- Terminal persistence: cmux restores workspaces and resumes agent sessions. The `cmux-zmx-enter`
  bridge, zmx and zsm are gone.
- Navigation: cmux's own shortcuts. The sticky Ctrl+0 Karabiner drive mode, `cmux-mode`, the `cmux-nav`
  Neovim plugin and `cmuxx` are gone.
- Agent fan-out: Claude Code agent teams, enabled with `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS`. The
  `dispatch-claude` skill is gone.
- Browser: cmux intercepts a terminal's `open`. The `plannotator-browser` wrapper and Neovim's
  cmux-specific branch are gone.
- Documentation: the official `cmux*` skills, pinned at the installed version, plus a short `cmux-local`
  note for machine specifics.

**Trade-offs (the gaps that remain):**
- cmux has no pane-resize shortcut, and splits open right or down only.
- Teammates no longer each get a cmux sidebar workspace.
- cmux resumes an agent, and runs a `--command`, by typing into the new shell, so prompts must start
  in insert mode ([cmux#12772](https://github.com/manaflow-ai/cmux/issues/12772),
  [cmux#1900](https://github.com/manaflow-ai/cmux/issues/1900)).

**History:**
- 2026-09-16 — cutover executed. Ten agent sessions were migrated into native tabs, then a cmux restart
  restored them unattended.

---

## Decision 10: Compaction at Each Harness's Own Threshold

**Context:**
An overnight lead in Claude Code (Fable 5.2, 1M-token window) reached 796k tokens, and Jason compacted it
by hand twice. Claude Code then compacted on its own at about 967k on native-1M models (Fable, Opus 4.7
and later; lower since, see 2026-12-21 below), and Codex at 90% of a model's window (450k for GPT-6.1
Sol's 500k). A lower Claude Code window, 400k, was weighed on 2026-11-10 and not taken.

**Decision:**
Keep each harness's own threshold. Keep the Compact Instructions in `home/.agents/AGENTS.md` to guide
Claude Code's manual and automatic summaries. The summary prompt in Claude Code 2.1.323 asks the
summarizer to follow instructions available in context and gives that heading as an example. On
2026-11-18 we retired `meta-compact-safely`, removing its manual readiness check and its draft argument
for `/compact`. Its status report moved to `meta-status`. Heartbeat leads resume from the durable record
required by `lead`. Other sessions rely on the summary and any records their own workflow keeps.

**Value against cost:**
- 400k against the default, modeled from that night's 327 answered requests at Fable 5.2's API list
  price: $3.44 to $8.45 a night cheaper (about 4% to 11%), with four compactions instead of one. How
  subscription quota counts cached reads is unpublished, so the saving in quota is unverified. The
  median time to the first completed content block, thinking included, was 3.0 s below 200k tokens of
  context and 6.9 s from 200k to below 800k; what 400k does to latency was not measured. No measured
  gain in answers for any model in use (no published long-context score for Fable 5.2, Opus 5.5 or Sol).
- The built-in prompt asks for relevant files and pending tasks. The Compact Instructions specify which
  identifiers to preserve verbatim, what ends each wait, and where to find the durable record.

**Return or revisit when:**
- Lower a window, in its own entry here, on dated cases of a session failing from long context
  (re-reading files it read, repeating a fixed mistake, losing track of state), when a vendor lowers its
  default or advises earlier compaction for agents, or when a published long-context score shows a model
  in use declining below its harness's threshold.
- Heartbeat's [Claude Code Auto-Compact Window Size](https://linear.app/heartbeat-chat/issue/HEA-7426/claude-code-auto-compact-window-size)
  researches the window: so far only list price argues for 400k, and nothing measured argues for the
  default. Its result reopens this entry.
- Revisit compaction recovery when a dated case shows a session resumed without information it needed
  to continue.
- Drop the Compact Instructions once Claude Code's own summary prompt keeps identifiers, in-flight signals
  and record paths.

**T3 Code, 2026-12-19**

Both Codex1 and Codex2 pass `-c model_context_window=872000` at launch. This is
[GPT-6.3 Astra's maximum in Codex](https://learn.chatgpt.com/docs/models).
Each model's own maximum still applies. The shared Codex configuration stays unchanged.

At Astra's 272,000-token default, an audit on Codex1 crossed the 244,800-token
threshold during its first turn and spent over three minutes compacting. The earlier
544,000-token override applied only to Codex2. Both providers now have room for
784,800 tokens before [automatic compaction at 90%](https://github.com/openai/codex/blob/rust-v0.179.0/codex-rs/protocol/src/openai_models.rs#L618-L629).

Longer requests can consume more [usage allowance](https://learn.chatgpt.com/docs/pricing).
Return to the default when it offers the same headroom or when extra usage or latency
outweighs the benefit of fewer interruptions. Changing launch arguments in T3 Code
0.1.16 reloaded the shared provider and interrupted all three active turns.

**Claude 2 in T3 Code, 2026-12-21**

Claude Code no longer compacts near 967k by default. Version 2.1.353 carries the notice that `auto`
"now autocompacts near {size} tokens instead of 1m to lower the cost of long sessions". Five automatic
compactions on Opus 5.6 that day fired between 369k and 473k tokens.

T3 Code's Claude 2 provider sets **Auto-compact after** (`autoCompactWindow`) to `1000000`, so its
threads can use the model's whole window. The value is fewer interruptions and fewer summaries: one
compaction took 57 seconds and cut a thread from 369k to 70k tokens. The cost is more tokens per request
in long threads; the 400k comparison above sizes it for one night. No gain in answers has been measured.
Claude Code outside T3 Code, and T3 Code's other Claude providers, stay on `auto`.

T3 Code's idle compaction ("Before the cache expires") is a separate setting and still applies.

Return to `auto` when its threshold is back near the full window, when extra usage or latency outweighs
fewer interruptions, or when the window research above favors a smaller window.

**Sources:**
- [Claude Code model configuration](https://code.claude.com/docs/en/model-config) ("default auto-compact
  thresholds") and [costs](https://code.claude.com/docs/en/costs), read 2026-11-10.
- Codex 0.167.0, `codex-rs/protocol/src/openai_models.rs` (`auto_compact_token_limit`), and its model list.
- The run behind it: Heartbeat's `docs/research/2026-11-10-lead-context-size/`.


## Decision 11: GPT-6.1 Terra at Max Effort Until the Next Sol

Superseded by Decision 14 on 2026-11-18.

**Context:**
Codex ranks GPT-6.1 Sol first in its model list (`codex debug models`, priority 1; Terra is 3), and
both GPT-6.1 Sol and Terra default to `low` effort. Sol was the OpenAI worker in `use-workers`, the reviewer of
Claude-authored instruction changes, the `claudex` model, and Codex's configured default.

**Decision:**
GPT-6.1 Terra (`gpt-6.1-terra`) at `max` effort replaces Sol in all four places: the `use-workers`
engine row and launch lines, the instruction-review rule in `home/.agents/AGENTS.md` (which now names
`use-workers`' OpenAI worker rather than a model), `claudex` (lead and sub-agents), and
`~/.codex/config.toml`'s `model` and `model_reasoning_effort`.

**Value against cost:**
- Jason's choice of model for his own and delegated OpenAI work, at the deepest effort below `ultra`.
- Fixing Terra at `max` removes task-by-task effort selection.

**Return or revisit when:**
- `codex debug models` lists a Sol newer than `gpt-6.1-sol`. That Sol then takes all four places, with its
  effort weighed per task like any other engine's (`use-workers`).
- Amended 2026-11-15 by Decision 12: that Sol takes the OpenAI worker role where another rule or skill
  calls for it, and the `claudex` and Codex lead defaults. The subagent default, with Terra's row and
  launch routes in `use-workers` and `claudex`'s subagent defaults, stays as Decision 12 records until it
  is decided again.

**Sources:**
- Codex 0.167.0 model catalog (`codex debug models`), listing `gpt-6.1-terra`
  with `max`, and CLIProxyAPI 8.0.58's `/v1/models` listing `gpt-6.1-terra`, read 2026-11-14.
- A `claudex` request captured 2026-11-14: `thinking: adaptive`, `output_config.effort: max`, which
  CLIProxyAPI 8.0.58 passes through as `reasoning.effort` (`internal/translator/codex/claude/codex_claude_request.go`).

## Decision 12: Subagents Default to Opus at High or Terra at Max

Amended by Decision 14 on 2026-11-18. Its OpenAI worker replaces Terra in the
subagent default. The Opus default still applies.

The global Workflow Rules make Fable and Astra opt-in across launch routes.
Decision 15 sets the Claude Code launch defaults.

**Context:**
Claude Code runs a subagent on the lead's model when the call, its agent definition and the configured
subagent default name none. On 2026-11-15 a lead on Fable 5.2 started three research agents without a
`model`, and all three ran on Fable 5.2.

**Decision:**
A subagent (an agent the lead launches to do part of its own work and report back, whatever launches
it) runs on Opus at `high` or Terra at `max` unless another rule or a skill indicates another model or
effort for that work, or Jason does in the chat (`home/.agents/AGENTS.md`, "Workflow Rules";
`use-workers` holds the launch mechanics). A peer chat Jason asks for and a typed-judgment call are not
subagents.

**Value against cost:**
- The rule prevents unchosen inheritance of the lead's model. The lead still selects between the two
  prescribed model and effort pairs.
- Cost: a Claude Agent fork inherits the lead's model and effort, so a Claude lead on different values
  must brief a fresh worker to delegate at the default.
- Cost: the vendors' own defaults, which they tune, are set aside for subagents.

**Return or revisit when:**
- A harness ships a subagent default that picks a cheaper model for delegated work by itself.
- The newer-Sol condition in Decision 11 occurs. Decision 11 continues to govern the OpenAI worker; this
  default is then decided again.
- Opus at `high` or Terra at `max` stops being the right price for bulk work.

**Sources:**
- Jason, 2026-11-15: "by default when you launch sub agents you should use opus high or terra max. ifother
  rules or skills or me in chat indicate otherwise, then that is something else."
- Claude Code's changelog (`~/repo-references/claude-code/CHANGELOG.md`): `CLAUDE_CODE_SUBAGENT_MODEL`,
  `CLAUDE_CODE_SUBAGENT_EFFORT` ("when nothing else names one, instead of inheriting the session's") and
  `CLAUDE_CODE_SUBAGENT_MODEL_FORCE`, read 2026-11-15.
- Codex's `agents.default_subagent_model` and `agents.default_subagent_reasoning_effort` supply a spawn's
  omitted model and effort (`~/repo-references/codex/codex-rs/core/src/agent/child_config.rs`), read
  2026-11-15.

## Decision 13: Codex Runs Get Full Access, Reviews Included

**Context:**
On macOS, without an explicit sandbox or permission profile and without managed requirements, Codex
0.167.0 defaults to `workspace-write` for a directory with a trust decision and `read-only` otherwise
(`derive_permission_profile`, `codex-rs/config/src/config_toml.rs`). `~/.codex/config.toml` sets `sandbox_mode = "danger-full-access"`
with `approval_policy = "never"`. Agents' launches kept that for work and narrowed reviews and opinions
to `--sandbox read-only`.

**Decision:**
A Codex run an agent launches runs with full access, reviews and opinions included, selected explicitly
at launch because a project's Codex config can override the user's (`home/.agents/AGENTS.md`, "Workflow
Rules"; `use-workers` and `review-2-independent` hold the launches).

**Value against cost:**
- Jason's judgment that the narrower sandboxes cost more in failed or fussy runs than they are worth.
- One launch shape for every run.
- Cost: Codex's sandbox no longer prevents writes. A reviewer's independence and its "change no file"
  rest on its brief. The paired runner checks native subagent calls and compares tracked Git state; it
  does not check reads of the other report or agents launched through a shell, and it does not compare
  untracked or ignored files or changes outside the checkout.
- Cost: whatever a run reads, from the web or a file, it can act on with the access Jason's account has.
  Restrictions outside Codex (the host's, macOS's) still apply.

**Return or revisit when:**
- A run changes or sends something it was not asked to.
- Jason judges a narrower Codex sandbox worth using again.

**Sources:**
- Jason, 2026-11-15, on hearing that two research runs were running with no sandbox: "i want to always
  just use that, the fuss is not worth it, let them be successful more of thetime".
- Codex source at `~/repo-references/codex` and two session records from 2026-11-15 whose
  `turn_context.sandbox_policy.type` read `read-only` (a review) and `danger-full-access` (a research
  run), read 2026-11-15.

## Decision 14: GPT-6.2 Sol at xhigh as the OpenAI Worker

Amended by Decision 28 on 2026-12-21: the pair names GPT-6.3 Astra, and Sol is out.

**Context**

Decision 11 pinned the OpenAI worker until a newer Sol became available.
Codex 0.167.0 lists GPT-6.2 Sol first, with `low` as its default effort.

**Decision**

On 2026-11-18, Jason selected GPT-6.2 Sol at `xhigh` wherever Terra was
the OpenAI worker. [The OpenAI worker config](home/.agents/openai-worker.json)
holds the pair for `use-workers`, the paired reviewer, and `claudex`.
Codex's user config uses the same pair for direct launches. Zed's settings
name the same pair for its ChatGPT Subscription provider. The subagent choice still
includes Opus at `high`. The global Workflow Rules give the launch limits.

**Value and cost**

- Direct and delegated runs use Jason's selected pair consistently.
- Shell launchers read one source. Codex and Zed have native config fields
  that must be updated when the pair changes.
- A fixed effort replaces the harness default for ordinary launches.

**Revisit**

Revisit when Jason picks a different pair or the harness defaults match it
and an explicit setting adds nothing.

**Sources**

- Jason's ruling of 2026-11-18, quoted in the commit that adds this
  decision. The lead read “6.2” as GPT-6.2 Sol after checking the Codex catalog.
- Codex 0.167.0's model catalog and CLIProxyAPI's `/v1/models` listing,
  read 2026-11-18.
- [Zed v1.28.1's `list_models`](https://github.com/zed-industries/zed/blob/v1.28.1/crates/openai_subscribed/src/openai_subscribed.rs#L678-L725)
  reads picker-visible models and reasoning efforts from the authenticated
  Codex catalog. The source supports the settings change. Zed inference
  on this pair was unverified on 2026-11-18.

## Decision 15: Claude Code Starts on Opus

Amended by Decision 21 on 2026-12-15: default `effortLevel` and
`claude-opus-5-5` `maxEffortLevel` are set to `high`. Amended by Decision 27
on 2026-12-21: the pins name `claude-opus-5-6`.

**Context**

Opus 5.5 is Claude Code's usual account-type default. User settings can
store a model selected with `/model`. The dotfiles patch pinned Fable,
which would restore it on the next apply even though this Mac already
selects Opus 5.5.

**Decision**

Keep the explicit default in `home/.claude/settings.json.merge` and set it
to `claude-opus-5-5`. Set the defaults for unconfigured subagent launches
to Opus 5.5 at `high` with `CLAUDE_CODE_SUBAGENT_MODEL` and
`CLAUDE_CODE_SUBAGENT_EFFORT`. Explicit model choices and forks still
follow Claude Code's selection order and the global Workflow Rules.

**Value and cost**

Applying dotfiles sets the known launcher default and gives unconfigured
subagents an Opus default even in a session started on Fable. Both pins
need updating when the preferred Opus version changes.

**Revisit**

Remove the `model` pin when the account default reliably follows the launch
rule and the explicit version adds nothing. Remove the subagent pins when
Claude Code no longer runs an unconfigured subagent on the session's model.

**Sources**

- Jason's ruling of 2026-11-18, quoted in the commit that adds this decision.
- The live Claude Code `settings.json` model and the tracked merge patch,
  read 2026-11-18.
- [Claude Code model settings](https://code.claude.com/docs/en/model-config)
  and [subagent selection order](https://code.claude.com/docs/en/sub-agents#choose-a-model),
  read 2026-11-18.
- A Claude Code 2.1.323 `--init-only` probe on 2026-11-18 showed that shell
  values for the subagent model and effort survive conflicting settings
  values. `claudex` keeps its explicit OpenAI worker defaults.

## Decision 16: Plannotator Reviews Codex Plan Turns

**Context**

Plannotator 0.28.51's Codex integration runs on Stop. It can open a review
and keep the turn waiting when it finds a fresh plan in the current turn.
Its plan lookup does not check the turn's collaboration mode.

**Decision**

Use a local wrapper that reads the mode for the Stop event's turn from the
Codex rollout. Forward Plan turns to Plannotator for its usual plan selection
and review. The new command declaration goes through Codex's `/hooks` trust
workflow.

**Value and cost**

Selecting Plan mode selects the plan review workflow. Default turns finish
without opening it. The wrapper reads the rollout on Stop and depends on
Codex's `turn_context` format. A rollout without readable mode data for the
turn skips review.

**Revisit**

Remove the wrapper when Plannotator's Codex hook checks the mode for the
current turn itself.

**Sources**

- [Plannotator 0.28.51 Stop handler](https://github.com/backnotprop/plannotator/blob/v0.28.51/apps/hook/server/index.ts#L3179-L3221).
- [Codex hook trust and Stop payload](https://learn.chatgpt.com/docs/hooks).

## Decision 17: Zed Runs tsrs as Its TypeScript Server

**Context**

Zed's TypeScript server comes from the `tsgo` extension (1.1.0, server id
`typescript-ls`). With no `lsp.typescript-ls.binary`, it downloads the
latest `typescript` into its own work directory and runs that package's
native `tsc --lsp --stdio`. A folder whose `.zed/settings.json` sets no
binary gets that `tsc`. On 2026-11-19 two Zed windows on
`tmp/cell-design`, a subfolder of a Heartbeat worktree, ran two such
`tsc` servers and pushed memory pressure to red: the repository's
`.zed/settings.json` applies only to a window opened at its root.

**Decision**

The user settings set `lsp.typescript-ls.binary` to an inline `/bin/sh`
command. It runs the nearest `node_modules/.bin/tsrs` at or above the
window's root, and otherwise the global `tsrs`, which replaces
`typescript` in `scripts/data/npm/global-packages.txt`. With neither, the
server fails to start. A project's own `.zed/settings.json` binary still
wins (Heartbeat's `vpp ts check`, MeOS's `.machinery/code` tsrs). Zed
spawns the binary in the window's root with the login shell's environment,
and a configured `binary.path` bypasses the extension's download
(Zed 1.29.2, `get_language_server_binary` in `project/src/lsp_store.rs`).

**Value and cost**

No folder on this Mac starts `tsc`, `tsgo`, `tsserver` or `vtsls` for
TypeScript, matching the rule that every project type-checks on tsrs. The
cost is a one-line shell program kept inside the settings and one global
package kept current by the existing npm-globals step. A folder that wants
Effect's tsrs build and keeps it outside the root's `node_modules` needs
its own `.zed/settings.json`.

**Revisit**

Drop the override when the `tsgo` extension, or a tsrs extension for Zed,
resolves a project's tsrs and never downloads `typescript`.

**Sources**

- `zed-extensions/tsgo` v1.1.0, `src/tsgo.rs` (`language_server_command`,
  `install_package`), read 2026-11-19.
- Zed v1.29.2 `crates/project/src/lsp_store.rs` (`get_language_server_binary`),
  `crates/worktree/src/worktree.rs` (`resolve_relative_path`) and
  `crates/lsp/src/lsp.rs` (working directory), read 2026-11-19.
- Zed's workspace database and `ps` on 2026-11-19: windows on Heartbeat,
  MeOS and a scratch folder each ran tsrs and no other TypeScript server.

## Decision 18: An Attached T3 Code Thread Needs No Separate Go-Ahead

**Context**

T3 Code adds "Do not message or change it unless asked" to thread
references in the prompt it sends to the provider. The formatter in the
installed 0.1.13 has no setting for this sentence. The signed macOS bundle
records the SHA-256 of the ASAR header in `Info.plist`.

On 2026-11-30, the investigating agent diagnosed why another thread's turns
kept failing and cited the generated sentence when it asked for a separate
go-ahead to send the correction. Jason relayed the correction himself
before the investigating agent sent its follow-up.

**Decision**

The global `AGENTS.md` (T3 Code) removes the approval step introduced by
the generated sentence. The current request, existing ownership rules, and
tool approvals govern actions on the target thread. Its history remains
reference material.

**Value and cost**

The investigating agent can send a verified correction directly to the
agent doing the authorized work. Removing the app's prompt-level guard
means the agent must distinguish a thread attached for reading from one it
has authority to act on. The temporary rule also adds text to every session
that loads the global file.

**Revisit**

Remove the rule when the installed T3 Code runtime stops emitting the
sentence, including after disabling it through a shipped setting. Restore
the app's default if agents act on attached threads without authority.

**Sources**

- `pingdotgg/t3code` `v0.1.13`,
  `packages/shared/src/composerContextReferences.ts:397`, and main at
  `ffcd550046`, line 401, read 2026-11-30.
- T3 Code (Beta) 0.1.13: `app.asar` holds the sentence and `Info.plist`
  holds `ElectronAsarIntegrity`, read 2026-11-30.
- The ask to T3 Code to drop the sentence:
  [pingdotgg/t3code discussion 46156](https://github.com/pingdotgg/t3code/discussions/46156).

## Decision 19: Keep Linked T3 Code Review and Design-Feedback Threads Unarchived

Retired on 2026-12-13. Jason now relies on the ongoing design-partner conversation (Decision 20). Keeping finished reviews available through old links no longer justifies retaining them in active history. T3 Code (Beta) 0.1.15 still treats archived, unlisted threads as missing.

**Context**

In T3 Code 0.1.13, `t3_thread_organize(action: 'archive')` hides a
delegated child thread behind "This thread is no longer available." when
opened through its `t3-thread://` link (`apps/web/src/threadRoutes.ts:32-60`
checks archive status and ignores settlement status).

On 2026-12-03, a lead collected a requested Fable `xhigh` design review,
archived the child thread, and sent its link to Jason, who hit the
unavailable screen when opening it.

**Decision**

The global `AGENTS.md` (`## T3 Code`, with a pointer near the top for
Antigravity's 24 KB inline cap) instructs agents to leave any T3 Code
review or design-feedback child thread unarchived when its link has been
shared with Jason or will be shared with him.

**Value and cost**

Every design-feedback and peer-review link in chat remains readable even
after the work closes out. Retaining finished review child threads leaves
more settled child threads unarchived in T3 Code's history and adds a few
lines to the global rules file.

**Revisit**

Remove the rule once the installed T3 Code client can open an archived
delegated child thread from its existing `t3-thread://` link.

**Sources**

- `pingdotgg/t3code` `v0.1.13`:
  `apps/server/src/orchestration-v2/ThreadSettlementService.ts:383-404`
  and `apps/web/src/threadRoutes.ts:32-60`, verified 2026-12-03.
- Instruction review: `gpt-6.2-sol` at `xhigh` (Pass with edits),
  2026-12-03.

## Decision 20: Split Persistent Design Partner from Fresh Peer Review

**Context**

T3 Code's injected orchestration instructions state that "Every new delegate
review or re-check is a new `delegate_task` (brief, findings, objections),
never a `t3_thread_send`," and Heartbeat's `peer-review` skill echoed that
blanket rule. On 2026-12-11 (PR #6745), spawning seven fresh `delegate_task`
Fable threads forced each new run to rediscover the branch from scratch while
the one resumed Fable design-partner thread (`t3_thread_send`) delivered
sharper iterative feedback at lower quota spend.

**Decision**

Scope T3 Code's fresh-`delegate_task` instruction strictly to rounds that need
cold eyes, and split the workflow into two explicit modes in
`home/.agents/AGENTS.md` (and Heartbeat's `.claude/skills/peer-review/SKILL.md`):

- **Design partner (persistent):** one read-only side thread kept for a feature
  or design's life and resumed via `t3_thread_send` for ongoing check-ins, spot
  checks, and design iteration.
- **Peer review (fresh):** a new `delegate_task` when unbiased cold eyes are
  intentionally wanted for a formal gate, sign-off, or independent second
  reading. A later round that needs that reviewer's own reading carried forward
  (such as checking answers to its findings) resumes its thread.

**Value and cost**

Iterative architecture check-ins carry forward working context instead of
re-reading the codebase each round, while formal gate reviews keep an explicit
fresh-eyes option. Authors and leads must choose the mode intentionally rather
than following a single automatic path.

**Revisit**

Revisit if T3 Code adds native review-mode presets or if resumed design-partner
threads show measurable context-drift regressions on long-running features.
When the installed T3 Code stops injecting that instruction, remove the
sentence that scopes it from `home/.agents/AGENTS.md` and Heartbeat's
`peer-review` skill.

**Sources**

- Jason's ruling of 2026-12-11 on PR #6745 distinguishing a long-running design
  partner (`t3_thread_send`) from a fresh gate review.
- Instruction review: `claude-fable-5-2` at `xhigh` (Pass with edits on
  Heartbeat PR #6879 + dotfiles companion `550215b9`), 2026-12-11.

## Decision 21: Cap Claude Opus at `high` Effort and Exclude It from Reviews

Amended by Decision 27 on 2026-12-21: Opus 5.6 runs at `xhigh` in sessions
Jason starts. The `claude-opus-5-5` cap stays.

**Context**

Claude Code 2.1.323 permits `xhigh`, `max` and `ultrathink` on `claude-opus-5-5`.
`home/.claude/settings.json.merge` kept `"effortLevel": "xhigh"` from when Fable
was the default model (before Decision 15 switched `model` to `claude-opus-5-5`),
and live `~/.claude/settings.json` also carried `modelSettings["claude-opus-5-5"].effortLevel: "xhigh"`.
On 2026-12-15, a lead running in Antigravity (which truncates `~/.gemini/AGENTS.md`
at about 24 KB before `## Workflow Rules`) launched `claude-opus-5-5` at `xhigh`
as a second pre-code design reviewer, picked from T3 Code's model list, hitting
Claude's weekly quota limit.

**Decision**

Set top-level `"effortLevel": "high"` and `modelSettings["claude-opus-5-5"]` to
`{ "effortLevel": "high", "maxEffortLevel": "high" }` (with `claude-fable-5-2`
kept at `"effortLevel": "xhigh"`) in `home/.claude/settings.json.merge` and live
`~/.claude/settings.json`. In `home/.agents/AGENTS.md`, ban launching Opus for
reviews or above `high` effort under `## Workflow Rules`, add a one-line pointer
above Antigravity's 24 KB truncation cap so truncated harnesses read `## Workflow Rules`
before launching a worker, subagent, reviewer or design partner, update
`use-workers`, and remove `home/.codex/skills/opus-review/`.

**Value and cost**

- Claude Code clamps a `claude-opus-5-5` launch asked for at `xhigh` or `max` to
  `high` (probed with `--effort` on the CLI) and leaves Fable at `xhigh`. Not
  probed: the `ultrathink` keyword, which T3 Code sends as a prompt prefix with
  no effort value, and a launch through T3 Code.
- Cost: the cap also holds in sessions Jason runs himself on Opus;
  `modelSettings["claude-opus-5-5"]` must be updated when a newer Opus version
  supersedes `claude-opus-5-5`; and `home/.agents/AGENTS.md` carries one extra
  top-of-file pointer line.

**Revisit**

Revisit when Jason wants Opus for reviews or above `high` effort again, when a
newer Opus version replaces `claude-opus-5-5`, or when Antigravity raises or
removes its 24 KB global rules truncation cap.

**Sources**

- Jason's rulings of 2026-12-10 and 2026-12-15, quoted in the commit that adds
  this decision.
- Claude Code changelog 2.1.267 entry (`~/repo-references/claude-code/CHANGELOG.md`,
  `maxEffortLevel`) and `--init-only --debug` probes on Claude Code 2.1.323 on
  2026-12-15 verifying that `--model claude-opus-5-5 --effort xhigh` and
  `--effort max` clamp to `high` while `--model claude-fable-5-2 --effort xhigh`
  stays unclamped.
- Heartbeat companion issue: HEA-13689.
- Instruction review: `claude-fable-5-2` at `xhigh` (Pass with edits), 2026-12-15.

## Decision 22: Disable Claude Code Auto Memory and Auto Dream Globally

**Context**

Claude Code enables Auto Memory (`autoMemoryEnabled`, default `true`) and Auto
Dream memory consolidation (`autoDreamEnabled`) by default, writing and loading
`MEMORY.md` and topic files under `~/.claude/projects/<project>/memory/`. On
this multi-harness machine (Claude Code, Codex, Antigravity), auto-memory had
three concrete downsides:

- High baseline context overhead: a Heartbeat Claude session measured 31k tokens
  for the memory index alone out of 117k baseline tokens (`home/.agents/AGENTS.md`).
- Cross-harness drift and unreviewed rules: Claude-only notes are invisible to
  Codex and Antigravity, bypass instruction review, and accumulate stale or
  duplicated entries (22 files dissolved out of `~/meos/.claude/memory/` on
  2026-12-19; 120 files across 14 project directories under `~/.claude/projects/`).
- Redundancy with existing shared owners (`~/.agents/AGENTS.md`, project
  `AGENTS.md`, skills, `DECISIONS.md`, `Wiki/People/`, beads).

**Decision**

Set `"autoMemoryEnabled": false` and `"autoDreamEnabled": false` in
`home/.claude/settings.json.merge` and live `~/.claude/settings.json`. Leave
existing `~/.claude/projects/*/memory/` files untouched on disk so nothing is
lost before any future triage.

**Value and cost**

- Removes Claude Code's automatic memory-index prompt injection and background
  memory writes/consolidation across every repo without needing per-repo
  overrides.
- Cost: overrides two Claude Code defaults that Anthropic continues iterating on,
  and sessions will not capture ad-hoc per-project notes automatically; durable
  rules must go into shared instruction owners (`AGENTS.md`, skills, `DECISIONS.md`).

**Revisit**

Revisit if Claude Code ships cross-harness or reviewable/opt-in memory that adds
measured accuracy gains without baseline token bloat, or if Jason wants to
re-enable Auto Memory in a single repo via its project `.claude/settings.json`.

**Sources**

- Jason's ruling of 2026-12-19 ("i've been told to disable claude memory as its
  basicaslly a pure negative on agentic perf" → "globally").
- Baseline token measurement recorded in `home/.agents/AGENTS.md` (2026-11-08,
  31k tokens for memory index).
- Verified with `/Users/jasonkuhrt/.local/bin/claude --init-only --debug` on
  Claude Code `2.1.352` (2026-12-19): both keys present in binary and loaded
  cleanly with exit 0 and zero settings warnings.

## Decision 23: Use prek for pre-commit Configurations and Keep MeOS Hook-Free

**Context**

On 2026-11-07 the workstation switched from pre-commit to prek for repositories
with a `.pre-commit-config.yaml`. That same day MeOS retired both of its Git
guards. Claude Code loads the shared agent rules and a single directory link
exposes the skills to both harnesses.

**Decision**

Use prek for repositories with a pre-commit configuration. MeOS has no Git
hooks. Dotfiles keeps its own git-hooks runtime and executable plugins.

**Value and cost**

Prek reads the existing configuration as a single Rust binary without a Python
installation. Its compatibility with pre-commit determines which configurations
it can run. MeOS relies on the shared settings and directory link for its two
former checks.

**Revisit**

Revisit prek if it diverges on a configuration we use. Revisit MeOS hooks if a
commit-time check becomes necessary that the settings and link cannot provide.

**Sources**

- Workstation tool decision of 2026-11-07 and MeOS commit `2c8d40b64`.
- [Workstation Brewfile](scripts/data/Brewfile) and [Git hook plugins](.git-hooks/).

## Decision 24: Manage Stacked Pull Requests with gh stack

**Context**

The team did not use Graphite when the workstation tools were reviewed on
2026-11-07. GitHub's CLI already supported a chain of dependent pull requests.

**Decision**

Use `gh stack` to create, manage and push stacks to GitHub.

**Value and cost**

The existing GitHub CLI handles the stack. This choice ties the workflow to
GitHub's stack support and leaves Graphite-specific merge workflows uncovered.

**Revisit**

Revisit when a team Jason works with merges through Graphite.

**Sources**

- Jason's workstation tool decision of 2026-11-07 and `gh stack --help`.

## Decision 25: Match Code with ast-grep and Text with ripgrep

**Context**

A search for a call to `loadYaml` on 2026-11-07 found three text matches. Only
one was a call. Rewriting all three would also have changed prose or strings.

**Decision**

Use ast-grep for structural searches and multi-file code changes. Use ripgrep
and sd for text. Keep recurring lint patterns in the repository's
`sgconfig.yml`.

**Value and cost**

A syntax-tree match can select the actual call and leave comments and strings
alone. It requires a language-specific pattern and a preview of the matched
nodes before a rewrite.

**Revisit**

Revisit if agents still reach for text replacements on multi-file code changes
despite the shared skill.

**Sources**

- The 2026-11-07 search trial and the [ast-grep skill](home/.claude/skills/ast-grep/SKILL.md).

## Decision 26: Keep gitleaks Until the betterleaks v2 Migration

**Context**

The public dotfiles repository scans outgoing commits for secrets. The
2026-11-07 review identified betterleaks as the intended replacement, with v2
changing revision flags, configuration loading and allowlist syntax.

**Decision**

Keep gitleaks for the pre-push scan. Migrate the hook and its configuration
together when Homebrew distributes betterleaks v2.

**Value and cost**

Waiting avoids rewriting the hook and allowlist twice. Until the migration the
scan continues to depend on gitleaks and its configuration format.

**Revisit**

Revisit when betterleaks v2 is the Homebrew release.

**Sources**

- [Pre-push scanner](.git-hooks/pre-push.d/10-gitleaks.sh), [configuration](.gitleaks.toml)
  and [migration task](tasks.md).

## Decision 27: Opus 5.6 Is the Default, at `xhigh` in Jason's Chats

**Context**

Opus 5.6 replaces 5.5, which Decision 21 names as a reason to revisit its cap.
Claude Code recommends starting 5.6 at `medium`, its default, and says effort
levels don't carry over between models. Decision 21's cap was keyed to
`claude-opus-5-5`, so 5.6 had none.

**Decision**

In `home/.claude/settings.json.merge` and live `~/.claude/settings.json`, set
`model` and `CLAUDE_CODE_SUBAGENT_MODEL` to `claude-opus-5-6`, and set
`modelSettings["claude-opus-5-6"]` to `xhigh` for both `effortLevel` and
`maxEffortLevel`. `CLAUDE_CODE_SUBAGENT_EFFORT` stays `high`.

**Value and cost**

- Value: a chat Jason steers is work he judged worth his own time, so it gets
  the deeper effort without a manual change. He lowers it by hand for errands.
- Cost: more Claude quota and longer turns than `medium` or `high`. The size is
  not measured.
- Cost: the cap no longer stops an agent from launching 5.6 at `xhigh`. A
  `claude -p` launch without `--effort` also gets `xhigh`. The Workflow Rules
  and `use-workers` limit those launches; the settings don't.
- T3 Code sends its own effort with each thread, so this setting governs the
  terminal and the desktop app.

**Revisit**

Return to the vendor's default when Opus 5.6 at `medium` gives answers Jason
finds as good in his own chats, or when the weekly Claude limit is reached
because of these chats. Decide again when a newer Opus replaces 5.6.

**Sources**

- Jason's ruling of 2026-12-21, quoted in the commit that adds this decision.
- [Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/),
  read 2026-12-21.
- T3 Code's stored thread options for `claude-opus-5-6`, read 2026-12-21.

## Decision 28: GPT-6.3 Astra Is the Only OpenAI Model Until GPT-6.3 Sol

**Context**

Decision 14 made GPT-6.2 Sol the OpenAI worker. Codex 0.179.0 lists GPT-6.3
Astra first and has no GPT-6.3 Sol. Jason's Codex config and T3 Code already
default to GPT-6.3 Astra.

**Decision**

[The OpenAI worker config](home/.agents/openai-worker.json) and Zed's default
model name `gpt-6.3-astra`. Effort stays `xhigh`, which is also Codex's
configured effort. `use-workers`, `review-2-independent` and `claudex` read the
config, so they follow it. GPT-6.2 Sol runs nowhere, fallbacks included.

**Value and cost**

- Value: Jason's choice of model for his own and delegated OpenAI work, with
  one model across Codex, T3 Code, Zed and delegated runs.
- Cost: Astra's usage against the OpenAI limit compared with Sol's is not
  measured.
- Cost: Astra's default context window is 272,000 tokens against Sol's 500,000.
  Codex's config raises it to 872,000 (Decision 10); the other routes don't.

**Revisit**

Decide again when Codex lists GPT-6.3 Sol.

**Sources**

- Jason's ruling of 2026-12-21, quoted in the commit that adds this decision.
- `codex debug models` on Codex 0.179.0, read 2026-12-21.
