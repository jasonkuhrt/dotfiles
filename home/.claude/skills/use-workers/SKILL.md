---
name: use-workers
description: >-
  Weigh how to do or hand off work using its kind, size, fixed cost, existing
  context, steering, checking, quota windows, parallel runs and effort. Use when
  invoking /use-workers or asking for workers without naming a model, or
  considering a handoff. Jason invoking it means the work goes to workers and
  the lead keeps its tokens for briefs, steering and checking. Pick
  between the global defaults for Opus and the OpenAI worker and pick the run count,
  and explain why in one line; another engine or effort comes from a rule, a
  skill or Jason indicating it.
---

# Workers

`/use-workers`, or words asking for workers without a name, is the normal
case: weigh the considerations, pick between the global rules' default
engines and the number of runs, and say the
pick in one line. A name is the rare override.

Jason invoking it has already decided that workers do the work: the lead
stops doing the grunt work itself and spends its own tokens on briefs,
steering, checking results and the chat. The considerations then choose
which of the two default engines and how many runs, never whether to delegate.
Staying in the lead is an option only when an agent weighs a handoff on its
own.

- Bad: `/use-workers` on a sweep, and the lead reads the files itself
  because one deep run in the lead looked cheapest.
- Good: the same sweep handed to one deep OpenAI run, with the lead writing
  the brief and checking what comes back.

Choose in the context you hold.
The considerations below help cover the decision; they are not a routing
tree.
State the pick and the considerations that decided it in one line.
Another engine or effort is used only when another rule or a skill
indicates it for that work, or Jason does in the chat.

Use a worker Jason names and apply the global Workflow Rules to every launch,
including model inheritance and fallbacks.

Read the OpenAI worker's model and effort from
`~/.agents/openai-worker.json` before launching it. If the file can't be
read, link it to dotfiles' `home/.agents/openai-worker.json` or report what
blocks the launch. Launch using the configured pair. The global Workflow
Rules give the allowed models and efforts. Compare the run's reported
selection with the intended pair.

A second independent review can surface findings the first missed. Check
each finding against its evidence. `review-2-independent` owns the paired
launch and reconciliation.

| Engine | Useful strengths                                                  | Quota and handoff cost                                           | Route                                                             |
| ------ | ----------------------------------------------------------------- | ---------------------------------------------------------------- | ----------------------------------------------------------------- |
| Jev    | Typed judgments over supplied evidence                            | TypeSafe quota; supplied state, no conversation                  | `typesafe` (`typesafe-ai`)                                        |
| Sonnet | Only when indicated: fully briefed work, easy app steering        | Claude quota; fresh context and result checking                  | Claude app or Agent tool; Conductor: `claude`, `sonnet-5-5-1m`    |
| OpenAI worker | Fully briefed work, bulk reads, mechanical edits and reviews | OpenAI quota; fresh context and result checking | Configured model and effort; Conductor agent: `codex` |
| Opus   | Chat context, taste and design; lead, inheriting fork or subagent | Claude quota; an inheriting fork can reuse context               | Lead or Claude session/Agent tool, using the available Opus model |
| Astra  | Reasoning worker or reviewer only when Jason names Astra for the work (Workflow Rules) | OpenAI quota; fresh context and result checking | `gpt-6-astra`; Conductor: `codex`, `gpt-6-astra` |
| Fable  | Claude worker or reviewer only when Jason names Fable for the work (Workflow Rules) | Claude quota; app or CLI session | Use the Claude route with the requested model id. From Codex, use `fable-review` for a review. |

How it launches depends on where the lead runs; see
[Where you run](#where-you-run). `gate-peer-review` owns whether existing
review is sufficient and what needs review; the repository's `review`
skill owns criteria. This skill supplies launch and result mechanics.
The lead is the session steering the work, Claude or Codex; a worker's
assignment determines its role, not its harness.

## Considerations and why they matter

1. **Kind of work.** Jev returns typed judgments over supplied evidence;
   `typesafe-ai` explains its contracts. The OpenAI worker and Sonnet are useful for
   fully briefed work that needs none of the chat's context. Opus can carry the
   chat's story, taste and design. Each is good at different work at a
   different price; this is information, not a kind-to-engine mapping.
2. **Size.** Compute tokens read and written as bytes divided by four and
   account for the proposed runs. This is most of the work's cost.
3. **Fixed cost of a run.** Every run pays a baseline before useful work,
   then the brief and files it rereads. A Heartbeat Claude session measured
   about 117k baseline tokens on 2026-11-08 (`get_usage`): MCP tool schemas
   35k, system tools 30k, memory index 31k, system prompt 11k, skills 10k.
   A subagent's baseline is likely different and remains unmeasured. Compare
   repeated overhead with each run's useful work: similar work split many
   ways can mostly buy overhead. Shrinking the baseline helps every run.
4. **Context the lead already holds.** The lead or an inheriting fork may
   be cheapest for work that depends on the chat's state: a fresh worker
   rebuilds that context from a brief and its own reads.
5. **Steering.** Consider whether Jason or the lead will want to talk to
   the run while it works. A Claude app session is easiest to chat with;
   a `codex exec` run takes a correction only by being stopped and resumed,
   because nothing reaches its turn while it runs; Jev takes none. Steering
   an unreachable run can cost a restart.
6. **Checking the result.** Someone reviews what a worker returns. When
   checking costs about as much as doing, handing off saves nothing.
7. **Quota and its windows.** Read Claude's percent used per window and
   reset times from desktop `get_usage` when available; state unavailable
   readings. The OpenAI worker and Astra spend OpenAI quota; Jev spends TypeSafe's. Every
   window resets: near a cap, that pool is best reserved for what nothing
   else can do; work nobody waits on can wait for a reset, while room near
   reset can be cheap. Compute available readings rather than guessing.
8. **Parallel.** Pieces of one task that don't need each other's finished
   result run at the same time, one worker each, in the checkout the task
   lives in. The global Workflow Rules own this; [Workers in one
   checkout](#workers-in-one-checkout) has what each brief says.
9. **Effort.** Opus and the OpenAI worker keep their defaults unless a
   different allowed effort is indicated. For another engine indicated without
   one, weigh the reasoning the work needs: extra effort costs more and is
   wasted on mechanical work. Pass the chosen effort where supported.

Compute the available size and quota numbers when choosing a worker.

- Bad: similar classification work nobody was waiting on, split across
  19 Opus subagents, each rereading the same rules at 99% weekly usage.
- Good: Jev buckets the files, one deep OpenAI run reads and writes the targets,
  and the lead spends its tokens on the brief.

### Four questions about independent side work

These questions make context and steering costs visible; they do not decide
the engine or take the decision away from the lead.

1. **Can it be briefed in full now?** Include the question, files, done
   condition and report shape. Missing chat state makes a fresh run rebuild it.
2. **Is it steerable from here?** A long run can work well when the lead
   can reach it.
   - Bad: campaign units hidden in `claude --bg` sessions because the lead
     read "short-lived" as ruling out long app sessions.
   - Good: app sessions the lead can message and Jason can open.
3. **Is its result an input or the main line?** Facts, measurements,
   findings and an approved edit list are easier to brief than the thing
   the chat is still designing.
4. **Does it need a design call?** API, abstraction, naming, taste and text
   the user will read benefit from the lead's context and final edit.

For a non-fork Claude Agent call, pass the chosen `model` and `effort`:
`model: "opus"` and `effort: "high"` for Opus at the default. An agent
definition, a configured subagent default (including `claudex`) or
an environment setting can supply or override them, so check the actual
model and effort where the harness shows them. A Claude fork runs on the
lead's model and effort: use one when those are the chosen values, or when a
rule or Jason asks for a fork. The OpenAI worker launches by the route
[Where you run](#where-you-run) gives.

## Examples

- A worker measures four tasks' peak memory while the lead chooses the
  concurrency budget using the result and the chat's constraints.
- A worker offers a second opinion on a WASM build's fit for Cloudflare
  Workers while the lead keeps the library API design.
- The lead writes an approved Linear edit list; a worker applies it when
  the saved work exceeds the handoff and checking costs.

## Workers in one checkout

Workers doing pieces of one change share the lead's checkout and branch and
edit at the same time, the same files included. Each brief says:

- which other pieces are being built beside it, in a line each;
- to read a file again right before each edit to it, and to edit with small
  exact replacements, never by rewriting a file from an earlier read;
- never to revert, reset, stash or check out a change it did not make, and to
  build on an edit that crosses its own;
- that a failing check in something it did not touch may be another worker
  mid-edit: rerun it once before treating it as its own;
- not to commit, unless `top-down`'s one-index rule is active: the lead
  commits as pieces finish;
- its own port for anything it runs that binds one.

- Bad: four workers on one app, each in a worktree and branch of its own, so
  the lead merges four branches that changed the same files.
- Good: the four in the lead's checkout, launched in one message, each brief
  naming the other three.

## Where you run

Launch each worker with the first-class agent feature of the place the lead
runs in: the one that lets the lead steer it and the user see it. In
Conductor, Conductor launches every worker; in the Claude desktop app, the
app launches a `sonnet` one. `sonnet`, in the table and in the launch
sections below, stands for any Claude model: for Opus at `high`, pass `opus`
(`claude-opus-5-5` in the app) and `high` where they give Sonnet's. Elsewhere
on a Mac, a worker on the lead's own
harness is that harness's sub-agent, and a worker on the other harness runs
as that harness's CLI in a subprocess:

| Where the lead runs                                  | `sonnet`                        | `astra`, `openai-worker`         |
| ---------------------------------------------------- | ------------------------------- | ------------------------ |
| A Conductor cloud workspace (`CONDUCTOR_IS_LOCAL=0`) | a Conductor session             | a Conductor session      |
| The Claude desktop app, as a Claude lead             | an app session: `start_session` | subprocess: `codex exec` |
| A Mac terminal, as a Claude lead                     | sub-agent: the Agent tool       | subprocess: `codex exec` |
| A Mac, as a Codex lead                               | subprocess: `claude -p`         | sub-agent: `spawn_agent` |

A lead is in the Claude desktop app when its tools include
`mcp__ccd_session__start_session`. A Mac terminal covers Claude Code in a
shell and a local Conductor workspace, which gets no Conductor API URL or
token.

- Bad (2026-10-31): a lead in the Claude app sent its Sonnet workers to the
  Agent tool, which the app blocks from writing outside the lead's own
  worktree, then to `claude --bg` sessions outside the app.
- Good: one app session per worker, in the checkout its work belongs to, which the lead
  steers with `SendMessage` and Jason opens from his sidebar.
  A Codex lead may instead make the worker a peer thread (`dispatch-codex-peer`)
  when the user should watch or steer it in its own chat.

Claude reviews dispatched from Codex follow the shared independent-review
workflow in `~/.codex/skills/.shared/independent-review/workflow.md`, which owns
connection diagnosis, dispatch and verification. Its route takes precedence
over the generic Claude worker routes here.

## Every worker stays reachable

- A worker is a session the lead can stop: an app session, a Conductor
  session, a `codex exec` run, a `claude --bg` session (`claude stop <id>`),
  or a cloud session the app starts (`start_session` with `target: "cloud"`),
  which takes a message but can't answer, so its PR and transcript confirm
  the stop.
- Never a routine run (RemoteTrigger). Once it fires, no message reaches it
  and no tool stops it; only its claude.ai page does. RemoteTrigger's `run`
  ignores a body's events and starts a fresh session on the stored prompt.
- The lead paces its workers with its own loop: a background watcher, or
  `/loop` with a wakeup. A routine is for a schedule, never for a worker.
- When the app refuses a cloud start (Remote Control, below), ask Jason in one
  line or use Conductor.
- Bad (2026-11-01): nine campaign units launched as one-time routines a few
  minutes out. After the pause, five kept pushing and undrafting PRs, and
  only Jason could stop them, one claude.ai page at a time.
- Good: the same units as cloud sessions the app starts, each in
  `ListAgents`, stopped by one message each.

## Launching in Conductor

A worker is a new session in the lead's own workspace, so it shares the
workspace's files and branch, and the user sees it in Conductor's sidebar and
can steer it there.

1. **Brief.** Write the brief to `.context/workers/<name>-<slug>.brief.md` in
   the workspace (`.context` is Conductor's uncommitted handoff folder). It
   names its report file, `.context/workers/<name>-<slug>.report.md`, which
   the worker writes before it ends its turn.
2. **Launch.**

   ```sh
   ws=${CONDUCTOR_WORKSPACE_ID:-$(conductor --json session status \
     "$CONDUCTOR_SESSION_ID" | jq -r .workspaceId)}
   conductor --json session create --workspace "$ws" \
     --agent <agent> --model <model> --effort <effort> \
     --name "<name>: <slug>" \
     --message "Read .context/workers/<name>-<slug>.brief.md and do exactly what it says." \
     > .context/workers/<name>-<slug>.session.json
   ```

   The agent and model come from the table; use an indicated effort.
   Otherwise use the selected engine's default effort. Weigh effort for
   an engine without a roster default.
   The result
   holds the session's `id` and its `deepLink`; give the user the link with
   the one line on what the worker is doing. Without the `conductor` CLI,
   the same call is `POST /v0/sessions` with `workspaceId`, `agent`, `model`,
   `effort`, `name` and `message`, authorized with `CONDUCTOR_API_KEY`, or
   with `CONDUCTOR_API_TOKEN` when that is unset.

   Confirm the launch about two minutes later: the session has messages, and
   a new workspace reads `ready`, not `deleted` with an `errorMessage`. A new
   workspace's `branch` must already exist on the remote: Conductor fetches
   it and deletes the workspace when it can't. A branch the worker creates is
   named in the brief instead.

3. **Wait** with a watchdog in a background shell, never a model loop. Every
   5 minutes it reads each worker's status and newest message, and wakes the
   lead when one errors, finishes its turn, or goes 20 minutes without a
   message, and every 30 minutes regardless, so the lead checks in. `status`
   alone can't tell a dead worker from a busy one: a session can read `idle`
   or `working` for a whole run, so a loop that waits for `working` and then
   `idle` can sit on a worker that never started.

   Bad: two workspaces created with `branch` set to branches that didn't
   exist yet.
   Conductor deleted both at once, and a loop waiting for `working` ran 60
   minutes before anyone looked. Good: each launch confirmed two minutes
   later from the workspace's status and the session's first messages, then a
   watchdog that wakes the lead on a stall and every 30 minutes.

4. **Correct** a running worker with
   `conductor message create --session <id> --message-file <file>`. The
   message is steered into its running turn. Never `conductor session cancel`:
   it drops queued messages.
5. **Read** the report file. When it is missing, read the session's last
   messages with `conductor --json session message <id> --limit 20`,
   redirected to a file.
6. **Archive** the session with `conductor session archive <id>` once you have
   checked its result. For Fable feedback across rounds, follow the global
   Workflow Rules and archive the session when its assignment ends.

A review or an opinion says in its brief that it changes no file except its
report: a Conductor session has no read-only switch.

## Launching from a Codex lead on a Mac

- **`astra`, `openai-worker`:** Codex's `spawn_agent`, with
  its model override set to the worker's model, its effort where the tool
  takes one (the indicated effort, otherwise the OpenAI worker's configured
  effort or the weighed effort for Astra), and `fork_turns: "none"`, since the brief carries what it
  needs. When the work needs the chat's context, a full-history fork
  (`fork_turns: "all"`) is an option; set the chosen model and effort in the
  spawn where the tool exposes those overrides. Its final answer comes back to you when it finishes; correct it with
  `send_message`. When the tool's list of model overrides lacks the model,
  launch it with `codex exec` as below. A native Codex subagent inherits its
  parent's permission profile; report a restriction inherited from the
  parent.
- **`sonnet`:** Claude Code's CLI in the background:

  ```sh
  claude -p --model sonnet --effort <effort> \
    --permission-mode bypassPermissions --output-format json \
    "<prompt, or: Read <brief's path> and do exactly what it says.>" \
    < /dev/null > <scratch>/sonnet-<slug>.json 2> <scratch>/sonnet-<slug>.log
  ```

  Call it by its plain name, `claude`, so whatever the user's machine puts on
  that name applies, such as a launcher that picks which account runs it.

  The JSON's `result` is its final message and `is_error` says whether it
  failed; a usage limit shows there as an error result. Correct it with the
  same command, adding `--resume <session_id>` and the correction as the
  prompt.
  `bypassPermissions` because nobody is there to approve its tools: the brief
  says what it builds and which pieces are being built beside it, and a review's brief says it changes no file but its
  report.

## Launching `sonnet` from a Claude lead in the Claude app

- Write the brief to a file. Call `mcp__ccd_session__start_session` with
  `initiation: "user_asked"` for the user's task, `context: "fresh"`,
  `model: "claude-sonnet-5-5"`, the calculated `effort`, a `title`, a short `name`, `prompt`
  `Read <brief's path> and do exactly what it says.` and a `background` of
  at least 80 characters on the goal the work serves.
- A piece of the lead's own change takes `use_worktree: false`, which starts
  it in the lead's checkout ([Workers in one checkout](#workers-in-one-checkout)).
- Work that is a branch or PR of its own takes `use_worktree: true`. Its
  worktree is cut from the lead's base branch, so a brief that needs another
  base says which (`git switch -c <branch> origin/develop`), or the call
  passes `source_branch`. A review or an opinion takes `use_worktree: false`,
  and its brief says it changes no file but its report.
- Say in one line in the chat what it is doing, with its link,
  `[<title>](#local_<id>)`, from the result.
- Correct it while it runs with `SendMessage` to its `local_…` id. It keeps
  its context.
- When its turn ends, a note brings the lead back with the first 400
  characters of its report; read the report file before acting on it.
- The app refuses a start on a turn that another session's message or an
  automated event began, such as a background watcher's notice. A start that
  comes due then waits for the user's next turn, or for the
  `<side-sessions-event>` turn a finishing worker brings.
- The app also refuses every start while the user is connected over Remote
  Control ("you can start a session only on a message typed in the desktop
  app"). Then a unit that needs no steering launches at once as a CLI
  background session, in the lead's checkout for a piece of its change:
  `claude --bg --name <name> --model sonnet --effort <effort> --permission-mode bypassPermissions "Read <brief's path> and do exactly what it says." < /dev/null`.
  The lead can't message it mid-run (`--resume` starts a copy), so its brief
  says to write a blocking question in its report and stop.
  - Bad (2026-11-01): holding a unit that removes reruns from every other
    worker until the user is back at the desktop.
  - Good: the same unit launched with `claude --bg` on that turn, and one
    line in the chat saying why.

## Launching `sonnet` from a Claude lead in a terminal

- Write the brief to a file, then call the Agent tool with
  `subagent_type: "general-purpose"`, `model: "sonnet"` and calculated `effort`,
  and the prompt `Read <brief's path> and do exactly what it says.` It runs in
  the background; its completion notice brings you back.
- A worker doing a piece of the lead's own change edits the lead's checkout,
  beside the other workers ([Workers in one checkout](#workers-in-one-checkout)).
  Pass `isolation: "worktree"` only when its task is a branch or PR of its own,
  never for a piece of one change.
- To correct a run, send it the correction with `SendMessage`. It keeps its
  context.

## Launching `astra` and `openai-worker` with `codex exec`

A Claude lead on a Mac launches them this way, and so does a Codex lead whose
`spawn_agent` can't take the model.

```sh
codex exec -C <dir> --skip-git-repo-check --sandbox danger-full-access \
  -c 'model="<model>"' -c 'model_reasoning_effort="<effort>"' \
  -c "agents.default_subagent_model=\"$worker_model\"" \
  -c "agents.default_subagent_reasoning_effort=\"$worker_effort\"" \
  -o <scratchpad>/<name>-<slug>.txt \
  "<prompt, or the brief's path>" \
  < /dev/null > <scratchpad>/<name>-<slug>.log 2>&1
```

Read `worker_model` and `worker_effort` from `~/.agents/openai-worker.json`.
Use those values for `<model>` and `<effort>` when launching `openai-worker`,
with an allowed effort override when indicated. For `astra`, use
`gpt-6-astra` and the indicated or weighed effort. `<name>` is the worker's
name. The two `agents.default_subagent_*` flags use the configured OpenAI
worker for Codex subagents whose launch omits a model and effort.

- Run it in the background (`run_in_background: true`) and keep working; the
  completion notice brings you back.
- `--skip-git-repo-check` is on every command, so a run starts from any
  `<dir>`: a skill folder, a scratchpad, the home directory. Without it,
  Codex refuses any directory that is neither a git repo nor under a trusted
  path in `~/.codex/config.toml`.
  - Bad: `-C ~/.claude/skills/<skill>` without the flag. The run exited
    at once with "Not inside a trusted directory", and the lead relaunched
    it from another directory by hand.
  - Good: the same `-C`, with the flag, starting on the first try.
- Name the model and effort on every command so the launch is independent
  of project and user config defaults.
- The two `agents.default_subagent_*` flags hold for any sub-agents the run
  splits its task across. Without them those run on the config's default
  sub-agent model, and part of the task is done by a model nobody chose.
- `< /dev/null` is required. Without it a background run waits forever at
  "Reading additional input from stdin...".
- Read the log's head within about 15 seconds. A live run shows
  `model: <model>`, the selected reasoning effort and `session id: <uuid>`. A log
  holding only the stdin line is a hung run, not a slow one.
- Every run passes `--sandbox danger-full-access`, a review or an opinion
  included (the global rules). The flag is explicit because a project's own
  Codex config can override the user config's default. The log's head shows
  `sandbox: danger-full-access`; a run that shows another was restricted by
  its host: report that.
- Any run can edit and commit, and a review's brief says it changes no file
  but its report. Before and after a run, compare HEAD, the staged diff
  (`git diff --cached HEAD`) and the tracked working-tree diff (`git diff`)
  in `<dir>`: `git status` alone can't show a second edit to a file that was
  already modified. If the directory is outside Git, compare the files given
  to the run, and report any comparison that could not be made. Untracked
  and ignored files are not covered. In a shared checkout, a difference is a
  reason to investigate, not proof of the run's action.
- A review is a `codex exec` whose prompt names the base to diff
  against and has the worker read the change through the repository's
  `review` skill at `small`, when the repository has one (`gate-peer-review`,
  "The reviewer"). Without one,
  `codex exec review --base origin/develop` with the same `-c` flags and
  `-c 'sandbox_mode="danger-full-access"'` reviews a
  branch you have no instructions for.
- To correct a run, stop it and continue its session:
  `codex exec resume <session id> "<correction>"`, with the same `-c` flags,
  `--skip-git-repo-check`, `-o` and redirects. Resume takes no `-C` or
  `--sandbox` (Codex 0.167.0 exits on either), so `cd <dir> &&` comes first
  and the sandbox is `-c 'sandbox_mode="danger-full-access"'`. A fresh
  `codex exec` starts from nothing. This is the only way to
  correct a `codex exec` run: its app server lives inside the process, so no
  message reaches its turn while it runs, and the process exits when the turn
  ends. A correction that can wait for the run to end is a resume after it.

Say in one line in the chat what each worker is doing, and give its result
once the run ends and you have checked it. A reply never promises app
access to an exec run it hasn't verified. The app's own threads are tagged
`Codex Desktop` in `~/.codex/sessions`; an exec run's are tagged `codex_exec`.
A routine run needs no thread he can watch. For a run he does want to
follow, start it in the app instead. `open
"codex://new?path=<folder>&prompt=<instruction>"` fills a new thread's box
without sending, and he presses Return (MeOS's decision note
`~/meos/MeOS/Decisions/Events, tasks and routines.md`, seen 2026-11-10). A
Codex automation is made the same way: only a thread the app runs can
create one.

- Bad: "Sol is getting the OpenAlex key:
  `codex://threads/01a1c641-4316-7750-94af-d0898ea32f02`", a link that opened
  nothing.
- Good: "Sol is getting the OpenAlex key", then, once it ends, the key checked
  against `/rate-limit` and the result in the reply.

`codex queue` never corrects a running worker. It stores the message and runs
it as a new turn once the thread is idle (Codex 0.167.0,
`ext/queue/src/service.rs:549`), and a `codex exec` run has exited by then,
so nothing runs it. "Queued message …" means stored, not delivered. Its
`--resume` flag loads the thread on another server and still waits for idle.

- Bad (2026-11-08): a lead queued "rebase onto main" to a running Sol worker,
  read "Queued message …" as delivered, and kept going. The worker finished
  on the old base without seeing it.
- Good: stop the run and `codex exec resume <session id> "rebase onto main"`,
  as the bullet above says.

## The brief

A worker takes a brief to the letter, Codex models most of all: a
prohibition at its widest, a permission at its narrowest.

- Write it whole: the question, the files, what done looks like, and the exact
  shape of the report.
- Say what each limit is for, and grant the small exceptions in advance ("an
  `export` keyword on an existing declaration is allowed; list each one").
- State a check against the specific sites ("the two casts at the call site are
  gone"), never as a whole-file count ("grep finds nothing"), which it will
  meet by rewriting unrelated code.
- Say what the worker builds and which pieces are being built beside it in
  the same checkout.

## Its result

The report is a claim, not evidence. Check it before it reaches the user or
anything is built on it: read the diff, run the checks it names, and reproduce
a review finding as a red test. Drop what doesn't hold, and tell the user only
what does.
