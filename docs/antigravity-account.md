# Antigravity accounts

`agy1` through `agy4` pin an Antigravity account. Plain `agy` follows `agy-default`, which starts at 1. Set `agy-default auto` in fish to use the quota about to expire. The choice persists across shells. From zsh or Bash, run `fish -c 'agy-default auto'`.

| Launcher | T3 instance ID | T3 display name | Personal Google Account |
| --- | --- | --- | --- |
| `agy1` | `antigravity` | Antigravity 1 | `jasonkuhrt@me.com` |
| `agy2` | `antigravity2` | Antigravity 2 | `antigravity2@kuhrt.me` |
| `agy3` | `antigravity3` | Antigravity 3 | `antigravity3@kuhrt.me` |
| `agy4` | `antigravity4` | Agy 4 | `antigravity4@kuhrt.me` |

Use Homebrew's `antigravity-cli` at **1.5.22 or newer**. Run `brew upgrade --cask antigravity-cli` if upgrading an existing installation. `just up` deploys the fish functions and the shims for `agy` and `agy1` through `agy4`. `~/.local/shims` comes before Homebrew on PATH in fish and zsh. `just agy-account-check` exercises the launchers against a fake binary in a disposable home.

## One file login per account for CLI and T3

Each CLI account gets `HOME=~/.agy-N` and `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1`. The launcher links rules and skills from the real `~/.gemini` when present: `AGENTS.md`, `GEMINI.md`, `config/skills` and `config/skills.json`. Embedded callers that already isolate their own profile — `agy acp`, or any call with `AGY_ACP_FORCE_FILE_STORAGE`, `GEMINI_HOME`, `ANTIGRAVITY_GEMINI_DIR`, `ANTIGRAVITY_APP_DATA_DIR`, `--gemini-dir`, or `--app-data-dir` — bypass the shim and exec `/opt/homebrew/bin/agy` directly so T3 Code keeps the real `HOME` (for `gh`, `infisical`, `~/.gitconfig`, etc.) and its own per-instance profile. The CLI and T3 share the matching instance's application-data directory through a symlink:

```text
~/.agy-N/.gemini/antigravity-cli
  -> ~/.t3/userdata/providers/antigravity/<sha256(instance ID)>/antigravity-acp
```

The hash is lowercase SHA-256 of the instance ID bytes, without a newline. For `antigravity` it is `ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32`; for `antigravity2` it is `8d5e93f3d782c7f8eb3441043b8610de34a13d6d25dcbf9d9ec6f713b9ad3742`; for `antigravity3` it is `2b1d6246d63bd2bf36f86ee425a88aa742e67fad2374896a2ac89327ec63747c`; for `antigravity4` it is `0354a39f93da6d471488adf13626fc79731e036efd1e43b47c49f471d395b207`. Both programs resolve their `antigravity-oauth-token` to that directory. Runtime files under the application-data directory are also shared within the account. If the CLI directory already exists independently, the launcher fails with both paths so its contents can be inspected before moving anything. A symlink at the token file itself can be replaced by a rename. Linking its parent directory preserves the shared path across a rename.

### Connect T3

In T3 Settings → Providers, use personal Google sign-in, set the environment on each instance, and sign in once to that instance with the email from the table. Add the environment flag before signing in and leave any existing macOS Keychain sign-in in place. Here is the corresponding fragment of `~/.t3/userdata/settings.json`. Preserve any other providers and settings when applying it.

```json
{
  "providerInstances": {
    "antigravity": {
      "driver": "antigravity",
      "displayName": "Antigravity 1",
      "enabled": true,
      "environment": [
        { "name": "AGY_CLI_FORCE_FILE_TOKEN_STORAGE", "value": "1", "sensitive": false }
      ]
    },
    "antigravity2": {
      "driver": "antigravity",
      "displayName": "Antigravity 2",
      "enabled": true,
      "environment": [
        { "name": "AGY_CLI_FORCE_FILE_TOKEN_STORAGE", "value": "1", "sensitive": false }
      ]
    },
    "antigravity3": {
      "driver": "antigravity",
      "displayName": "Antigravity 3",
      "enabled": true,
      "environment": [
        { "name": "AGY_CLI_FORCE_FILE_TOKEN_STORAGE", "value": "1", "sensitive": false }
      ]
    }
  }
}
```

Check that each instance has an `antigravity-oauth-token` file in its expected directory and that `agy1 usage --json`, `agy2 usage --json` and `agy3 usage --json` return quota. Inspect quota fields and file metadata only. After the first real OAuth refresh, confirm that the shared file still resolves to the same directory from both paths and that both clients can obtain quota with the renewed login. The source for T3's hash is `resolveAntigravityInstanceDirectories`. Its environment schema is `ProviderInstanceConfig`. [T3 auth support](https://github.com/pingdotgg/t3code/blob/v0.1.13/apps/server/src/provider/antigravityAuthSupport.ts), [T3 instance schema](https://github.com/pingdotgg/t3code/blob/v0.1.13/packages/contracts/src/providerInstance.ts).

### Add account 5

What worked for account 4 on 2026-12-17:

1. In the MeOS mail stack at `~/meos/.machinery/code/infra/alchemy.run.ts`, add `Migadu.Alias('Antigravity5Alias', { domain: domain.name, localPart: 'antigravity5', destinations: [mailbox.address] })` alongside `Antigravity4Alias`. From the infra package, run its `plan` and `deploy --yes` scripts. Verify delivery by sending from `jason-send@kuhrt.me` over SMTP and reading it back as `jason-archive@kuhrt.me` over IMAP (passwords in their MeOS Logins); the same IMAP reader picks up Google's emailed codes.
2. Create the MeOS Login `Google (antigravity5@kuhrt.me)` with `meos-op item create … --generate-password`. Jason registers the account on his iPhone in Safari at `accounts.google.com/signup` ("Use your existing email"); starting on the Mac led to a QR phone check that failed four times for account 3. iOS 1Password saves the password it used as a separate `accounts.google.com` item: copy that password into the canonical Login through a private JSON pipe, compare hashes, and archive the duplicate.
3. Sign the account in to the Mac's Chrome through `accounts.google.com/AddSession` with the saved password (no phone prompt for account 4). Open `one.google.com/plans`, pick Ultra **20x limits**, add the card in checkout. The checkout locks the country to Canada from the IP: a Canadian card bills in CAD (CA$279.99 plus Quebec tax, CA$321.92/month on 2026-12-17); a US card needs the US billing-address switch at `pay.google.com` first. The card's 3-D Secure step ("Verify it's you", a Cardinal Commerce window) fails with error 4100 when browse drives it, so Jason clicks **Subscribe** and finishes the bank's check in an ordinary Chrome tab; the card itself can be filled beforehand.
4. Turn on 2-Step Verification: add an authenticator at `myaccount.google.com/two-step-verification/authenticator`, put its "Can't scan it?" key on the Login as its one-time password, verify with a 1Password code, turn 2SV on, then save the backup codes on the Login.
5. Add T3 instance `antigravity5` (copy account 4's entry in `~/.t3/userdata/settings.json`). Sign it in without T3's UI: run `/opt/homebrew/bin/agy acp --gemini-dir <profile> --app-data-dir antigravity-acp --login` with `GEMINI_HOME=<profile>`, `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1` and any `SSH_CONNECTION`, feeding stdin from `tail -f <file>`. Open its URL with `login_hint`, approve, and read the code from the text of the `antigravity.google/oauth-callback` page (the page strips it from its URL). The first `agy5 usage --json` returns an eligibility link: choose the account, **Scan QR code**, and Jason scans it on the iPhone. Antigravity accepted account 4 about eight minutes after the scan, so poll `usage --json` rather than signing in again.
6. Add the `agy5` fish function and shim from `agy4`, add the hash to `t3_hash` in `agy-account-check`, run `just agy-account-check`. Put the instance first in T3's favourites and move unsettled threads with T3's thread configure tool, keeping each thread's model and thinking level.

## Automatic account choice

For each numbered instance with a nonempty file login, `agy` reads `usage --json`. It ranks the weekly quotas with capacity by the soonest reset. A group's five-hour limit can make its weekly balance unavailable. Gemini and Claude/GPT are independent groups, so either can make an account eligible. A missing or Unix epoch reset sorts last, and ties go to the lower account number. When every reported quota is exhausted, it uses the soonest reported weekly reset. With no usable weekly figures it uses the first account with a file login, or account 1 if none exists.

The success envelope has `conversation_id`, `status: "SUCCESS"`, `response` and `command`. `command.name` is `usage` and `command.data.groups[].buckets[]` contains `id`, `name`, `window` (`weekly` or `5h`), `remaining_fraction` (0–1), and `reset_time` (UTC timestamp). A weekly bucket with `remaining_fraction: 0.25` has 25% remaining. `1970-01-01T00:00:00Z` represents a window that has yet to start. [T3's fixture captured from agy 1.5.22](https://github.com/pingdotgg/t3code/blob/main/apps/server/src/provider/antigravityUsageLimits.test.ts).

## CodexBar

CodexBar 0.85.0's scoped Antigravity probe stages its own OAuth login in a temporary `HOME` and resolves `agy` on the login PATH. For the exact marker `SSH_TTY=codexbar-scoped`, `~/.local/shims/agy` preserves that home and every argument and execs `/opt/homebrew/bin/agy` with `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1`. Profile preparation and auto-selection are bypassed for that call. CodexBar's accounts still authenticate through CodexBar; opt-in quota refresh from an existing CLI profile is tracked in [the upstream feature request](https://github.com/steipete/CodexBar/issues/5264). [Exact 0.85.0 source](https://github.com/steipete/CodexBar/blob/v0.85.0/Sources/CodexBarCore/Providers/Antigravity/AntigravityScopedPrintFetch.swift), [local CodexBar setup](codexbar.md).

## Verification on macOS

On 2026-12-03, Homebrew `agy` 1.5.23 returned the sign-in error in an empty scratch home with `SSH_TTY=codexbar-scoped`, both with and without the force-file flag. The no-flag run selected file storage in that setup. The probe used a local proxy that rejected outbound traffic and the Keychain item's modification metadata matched before and after. Earlier runtimes can use the unlocked Keychain over SSH, as documented in agy's changelog and the T3 report. Retain the explicit flag so the intended storage is independent of that behavior. [T3 isolation report](https://github.com/pingdotgg/t3code/issues/41973).

With file storage forced, 1.5.23 attempted authenticated quota requests after reading a synthetic credential from the normal CLI path, a symlink at the token file, and a symlink at the application-data directory. Replacing the token via an atomic rename through the directory symlink reached the T3 path in the fake-binary test. The scratch probes used no live OAuth refresh. The success schema above comes from T3's captured output; the signed-out 1.5.23 run did not emit a successful usage payload.

## Delete when

| Workaround | Delete when | Upstream status on 2026-12-03 |
| --- | --- | --- |
| T3 per-instance `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1` | The installed T3 release sets it itself for personal Google sign-in. Verify a fresh personal instance writes a file login and its quota works. | [T3 storage fix](https://github.com/pingdotgg/t3code/pull/41982) open. |
| `SSH_TTY=codexbar-scoped` branch in the `agy` shim and matching fish guard | The installed CodexBar release sets `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1` on its scoped child. Verify the child reads its staged profile before removing the branch. | The installed 0.85.0 and [upstream source checked on 2026-12-03](https://github.com/steipete/CodexBar/blob/a26ca57b518667a659d69524c473af2735069612/Sources/CodexBarCore/Providers/Antigravity/AntigravityScopedPrintFetch.swift) set the marker alone. |
