# Antigravity accounts

`agy1`, `agy2` and `agy3` pin an Antigravity account. Plain `agy` follows `agy-default`, which starts at 1. Set `agy-default auto` in fish to use the quota about to expire. The choice persists across shells. From zsh or Bash, run `fish -c 'agy-default auto'`.

| Launcher | T3 instance ID | T3 display name | Personal Google Account |
| --- | --- | --- | --- |
| `agy1` | `antigravity` | Antigravity 1 | `jasonkuhrt@me.com` |
| `agy2` | `antigravity2` | Antigravity 2 | `antigravity2@kuhrt.me` |
| `agy3` | `antigravity3` | Antigravity 3 | `antigravity3@kuhrt.me` |

Use Homebrew's `antigravity-cli` at **1.5.22 or newer**. Run `brew upgrade --cask antigravity-cli` if upgrading an existing installation. `just up` deploys the fish functions and the shims for `agy`, `agy1`, `agy2` and `agy3`. `~/.local/shims` comes before Homebrew on PATH in fish and zsh. `just agy-account-check` exercises the launchers against a fake binary in a disposable home.

## One file login per account for CLI and T3

Each CLI account gets `HOME=~/.agy-N` and `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1`. The launcher links rules and skills from the real `~/.gemini` when present: `AGENTS.md`, `GEMINI.md`, `config/skills` and `config/skills.json`. Embedded callers that already isolate their own profile — `agy acp`, or any call with `AGY_ACP_FORCE_FILE_STORAGE`, `GEMINI_HOME`, `ANTIGRAVITY_GEMINI_DIR`, `ANTIGRAVITY_APP_DATA_DIR`, `--gemini-dir`, or `--app-data-dir` — bypass the shim and exec `/opt/homebrew/bin/agy` directly so T3 Code keeps the real `HOME` (for `gh`, `infisical`, `~/.gitconfig`, etc.) and its own per-instance profile. The CLI and T3 share the matching instance's application-data directory through a symlink:

```text
~/.agy-N/.gemini/antigravity-cli
  -> ~/.t3/userdata/providers/antigravity/<sha256(instance ID)>/antigravity-acp
```

The hash is lowercase SHA-256 of the instance ID bytes, without a newline. For `antigravity` it is `ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32`; for `antigravity2` it is `8d5e93f3d782c7f8eb3441043b8610de34a13d6d25dcbf9d9ec6f713b9ad3742`; for `antigravity3` it is `2b1d6246d63bd2bf36f86ee425a88aa742e67fad2374896a2ac89327ec63747c`. Both programs resolve their `antigravity-oauth-token` to that directory. Runtime files under the application-data directory are also shared within the account. If the CLI directory already exists independently, the launcher fails with both paths so its contents can be inspected before moving anything. A symlink at the token file itself can be replaced by a rename. Linking its parent directory preserves the shared path across a rename.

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

### Add account 4

1. In the MeOS mail stack at `~/meos/.machinery/code/infra/alchemy.run.ts`, add `Migadu.Alias('Antigravity4Alias', { domain: domain.name, localPart: 'antigravity4', destinations: [mailbox.address] })` alongside `Antigravity3Alias`. From the MeOS code workspace, plan and deploy `@meos/infra` using its `plan` and `deploy --yes` scripts. Verify that mail to `antigravity4@kuhrt.me` reaches the mailbox. The archive reader (`jason-archive@kuhrt.me` over IMAP, password in its MeOS Login) can read Google's emailed codes.
2. Create a 1Password MeOS Login `Google (antigravity4@kuhrt.me)` first. Register the personal Google Account on Jason's iPhone in Safari at `accounts.google.com/signup` ("Use your existing email"). Google checks the phone on that device. On 2026-12-09, starting sign-up in the Mac's Chrome led to a QR phone check. It failed four times with "We couldn't verify your info" in the YouTube app. iOS 1Password autofill may save a new password as a separate `accounts.google.com` item. Move that password into the canonical Login and archive the duplicate.
3. Subscribe in the Mac's Chrome, signed in as the new account. Google One's checkout locks the country to Canada from the IP, so first add the Brex card at `pay.google.com` → Add a payment method. Open **Billing address** and switch **Country** to **United States**, which clears the card fields, then fill the card and the US billing address. Then open `one.google.com/plans`. Under Ultra, choose **20x limits**, which is $199.99/month and 30 TB. The default is **5x limits** at $99.99. Check that the checkout names the account, **Google AI Ultra (30 TB)**, **$199.99/month** and **Mastercard-5047**, then subscribe. Put the authenticator seed (Google's "Can't scan it?" key) and the backup codes on the Login, then turn on 2-Step Verification.
4. Add T3 instance ID `antigravity4`, display name **Antigravity 4**, using the same driver and environment as account 3. To sign in without T3's UI, run the T3 binary with that instance's profile: `GEMINI_HOME=<profile> AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 SSH_CONNECTION=… antigravity acp --gemini-dir <profile> --app-data-dir antigravity-acp --login`. It prints a Google URL and reads the code from the `antigravity.google/oauth-callback` page on stdin. The first `agy4 usage --json` then returns an eligibility link. That link is a QR phone check, and scanning it on the iPhone passed for account 3.
5. Run `agy-account 4 usage --json` in fish. Once that account has a file login, plain `agy` includes it in auto mode. Set `agy-default 4` to pin it. For a dedicated `agy4` command in both shell types, add the matching fish function and shim using `agy3` as the template, add the instance's hash to `t3_hash` in the `agy-account-check` recipe, then run `just agy-account-check`. The fish functions and shims directories are linked into the home folder whole, so a new file there is live at once.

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
