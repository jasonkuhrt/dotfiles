# codex-account

Runs Codex as one of several accounts. `codex1` and `codex2` pin an account. Plain `codex` runs the one `codex-default` names, or with `codex-default auto` the account to finish next: of those with quota left, the one whose week resets soonest.

| Launcher | Shadow home | T3 instance ID | T3 display name | Account |
| --- | --- | --- | --- | --- |
| `codex1` | `~/.codex-1` | `codex` | Codex1 | `jasonkuhrt@me.com` |
| `codex2` | `~/.codex-2` | `codex_2` | Codex2 | `jasonkuhrt+2@me.com` |

Each account signs in once to its own shadow home (`~/.codex-1`, `~/.codex-2`). `~/.codex` itself is the shared hub (`config.toml`, `AGENTS.md`, skills, plugins, hooks, sessions, SQLite state) and is where the Codex desktop app runs — switching accounts in the desktop app overwrites `~/.codex/auth.json` without affecting any `~/.codex-N` login.

The tool is `codex-account.fish`, `codex.fish`, `codex-default.fish`, `codex1.fish`, and `codex2.fish` in `home/.config/fish/functions/`, backed by `home/.local/libexec/codex/codex-account-helper` and the POSIX shims in `home/.local/shims/` (`codex`, `codex1`, `codex2`). `~/.local/shims` comes before `~/.local/bin` on `PATH` in fish and zsh. `just codex-account-check` verifies the launchers against `scripts/tests/fake-codex-account.sh`.

## Shadow-home parity with T3 Code

T3 Code's Codex driver natively supports `homePath` (`~/.codex`) + `shadowHomePath` (`~/.codex-N`), which sets `CODEX_HOME=~/.codex-N` and symlinks every shared entry from `~/.codex` into `~/.codex-N` while keeping `auth.json`, `auth.lock`, `models_cache*.json`, `log`, `memories`, and `tmp` private. Both instances share T3 Code's continuation key (`codex:home:~/.codex`), so threads can move across accounts while keeping auth and usage separate.

`codex-account-helper prepare` implements the exact same overlay rules so CLI launches and T3 Code never conflict on `~/.codex-N`. Callers that already pass `CODEX_HOME` (T3 Code, CodexBar, or explicit `CODEX_HOME=... codex`) bypass the `codex` shim and fish function completely and exec `~/.local/bin/codex` directly.

### Connect T3

In `~/.t3/userdata/settings.json`, set `homePath` and `shadowHomePath` on each Codex instance:

```json
{
  "providerInstances": {
    "codex": {
      "driver": "codex",
      "displayName": "Codex1",
      "enabled": true,
      "usageAccess": "allowed",
      "config": {
        "homePath": "~/.codex",
        "shadowHomePath": "~/.codex-1"
      }
    },
    "codex_2": {
      "driver": "codex",
      "displayName": "Codex2",
      "enabled": true,
      "usageAccess": "allowed",
      "config": {
        "setupMode": "existing",
        "homePath": "~/.codex",
        "shadowHomePath": "~/.codex-2"
      }
    }
  }
}
```

## Signing in

Each account gets its own independent OAuth login so rotating refresh tokens never collide:

```sh
codex1 login
codex2 login
```

Verify with `codex1 login status` and `codex2 login status`.

## Automatic account choice

On `codex-default auto`, plain `codex` queries `https://chatgpt.com/backend-api/wham/usage` in parallel using each logged-in `~/.codex-N/auth.json` and chooses the eligible account whose weekly window resets soonest (ties go to the lower account number). Exhausted accounts (`allowed: false`, `limit_reached: true`, or any window `>= 100%`) sort after eligible ones. When no usage figures are reachable, it falls back to the first logged-in account (or account 1).

`codex-default N` pins an account across shells; `codex1` and `codex2` force one for a single launch.

## CodexBar

`scripts/data/codexbar-local.json` points `codexProfileHomePaths` at `["~/.codex-1", "~/.codex-2"]`, so CodexBar monitors both accounts using the launchers' own logins and keeps their OAuth tokens refreshed.
