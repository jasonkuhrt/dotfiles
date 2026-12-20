set quiet

dotctl := "DOTFILES_REPO_ROOT=" + justfile_directory() + " dotctl"
lua_paths := "home/.config/nvim/lua home/.config/nvim/local-plugins/file-ops/lua home/.config/nvim/local-plugins/file-ops/tests home/.config/nvim/local-plugins/kit/lua"
file_ops_plugin_path := "home/.config/nvim/local-plugins/file-ops"

[private]
default:
    just --list

up *args:
    {{ dotctl }} up {{ args }}

# Privileged setup: Touch ID for sudo, display sleep, fish as the login shell
sudo-setup:
    sudo bash scripts/sync-sudo.sh

# List symlinks into the repo that the deployment plan no longer contains; --force removes them
prune *args:
    {{ dotctl }} prune {{ args }}

macos-default-apps:
    home/.local/bin/duti-sync home/.config/duti.yml

macos-default-apps-check:
    home/.local/bin/duti-sync --check home/.config/duti.yml

# Upgrade every tool: Homebrew, App Store, uv, npm, pnpm, bun, Cargo, gh, self-updaters.
tooling-upgrade:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/tooling-upgrade.sh

# Upgrade explicitly selected npm globals without replacing linked local tools.
tooling-npm-globals-upgrade +packages:
    npm install --global {{packages}}

# Upgrade explicitly selected registry/git Cargo tools, retaining local source tools.
tooling-cargo-upgrade +args:
    cargo install --locked {{args}}

# Upgrade the standalone pnpm installation retained behind the Vite+ wrappers.
tooling-pnpm-upgrade:
    ~/Library/pnpm/bin/pnpm self-update

# Refresh Homebrew release metadata and inspect available updates.
tooling-brew-check:
    brew update
    brew outdated --json=v2

# Upgrade all or selected formulae using current CLT, retaining rollback versions.
tooling-brew-upgrade-formulae *names:
    env DEVELOPER_DIR=/Library/Developer/CommandLineTools HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew upgrade --formula {{names}}

# Upgrade selected apps after checking their running state.
tooling-brew-upgrade-casks +names:
    env DEVELOPER_DIR=/Library/Developer/CommandLineTools HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew upgrade --cask --greedy {{names}}

# Replace explicitly selected manual apps with managed Homebrew casks.
tooling-brew-install-casks +names:
    env DEVELOPER_DIR=/Library/Developer/CommandLineTools HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install --cask --force {{names}}

# Install an explicitly selected formula or cask.
tooling-brew-install +names:
    env DEVELOPER_DIR=/Library/Developer/CommandLineTools HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install {{names}}

# Repair a reviewed Homebrew link conflict after backing up the conflicting file.
tooling-brew-link formula:
    env HOMEBREW_NO_AUTO_UPDATE=1 brew link --overwrite {{quote(formula)}}

# Activate an upgraded service after checking for active work.
tooling-brew-service-restart name:
    brew services restart {{name}}

# Update selected App Store apps; use an interactive terminal for Touch ID.
tooling-mas-upgrade +ids:
    sudo -- mas upgrade {{ids}}

# Reinstall selected owned App Store apps when stale install metadata blocks updates.
tooling-mas-reinstall +ids:
    sudo -- mas install --force {{ids}}

# Use OrbStack's native updater after capturing the running container state.
tooling-orbstack-upgrade:
    orbctl update

# Capture running containers, their full configuration, and their Docker context privately.
tooling-containers-snapshot snapshot:
    #!/usr/bin/env bash
    set -euo pipefail
    umask 077
    snapshot_path={{quote(snapshot)}}
    test ! -e "$snapshot_path"
    test ! -e "$snapshot_path.context"
    test ! -e "$snapshot_path.inspect.json"
    docker context show > "$snapshot_path.context"
    docker ps --no-trunc --quiet > "$snapshot_path"
    container_ids=()
    while IFS= read -r container_id; do
        container_ids+=("$container_id")
    done < "$snapshot_path"
    if (( ${#container_ids[@]} )); then
        docker inspect "${container_ids[@]}" > "$snapshot_path.inspect.json"
    else
        printf '[]\n' > "$snapshot_path.inspect.json"
    fi

# Restore exactly the containers captured as running before an update.
tooling-containers-restore snapshot:
    #!/usr/bin/env bash
    set -euo pipefail
    snapshot_path={{quote(snapshot)}}
    docker_context=$(docker context show)
    if [[ -f "$snapshot_path.context" ]]; then
        docker_context=$(cat "$snapshot_path.context")
    fi
    while IFS= read -r container_id; do
        [[ "$container_id" =~ ^[a-f0-9]{12,64}$ ]] || { printf 'Invalid container ID in snapshot.\n' >&2; exit 1; }
    done < "$snapshot_path"
    restore_failed=0
    while IFS= read -r container_id; do
        if docker --context "$docker_context" container inspect "$container_id" >/dev/null 2>&1; then
            docker --context "$docker_context" start "$container_id" || restore_failed=1
        else
            printf 'Container no longer exists: %s\n' "$container_id" >&2
            restore_failed=1
        fi
    done < "$snapshot_path"
    exit "$restore_failed"

# Upgrade the global Vite+ manager.
tooling-vite-upgrade:
    ~/.vite-plus/bin/vp upgrade

# Make latest Node LTS the managed default and clear stale session pins.
tooling-node-lts:
    ~/.vite-plus/bin/vp env install node@lts
    ~/.vite-plus/bin/vp env default node@lts
    ~/.vite-plus/bin/vp env use --unset node

# Update the npm/npx managed default independently of project managers.
tooling-npm-upgrade:
    ~/.vite-plus/bin/vp env install npm@latest
    ~/.vite-plus/bin/vp env default npm@latest

# Upgrade the official standalone Codex CLI installation.
tooling-codex-upgrade:
    curl -fsSL https://chatgpt.com/codex/install.sh | sh

# List Apple-managed updates, including Command Line Tools.
tooling-apple-check:
    softwareupdate --list

# Install an exact Apple Command Line Tools update using interactive sudo and Touch ID.
tooling-apple-clt-upgrade label:
    #!/usr/bin/env bash
    set -euo pipefail
    update_label={{quote(label)}}
    if [[ "$update_label" != "Command Line Tools for Xcode "* ]]; then
        printf '%s\n' 'Only Apple Command Line Tools updates are supported.' >&2
        exit 1
    fi
    if [[ ! -t 0 ]]; then
        printf '%s\n' 'Run this recipe in an interactive terminal (Codex exec_command: tty=true) so sudo can offer Touch ID.' >&2
        exit 1
    fi
    exec /usr/bin/sudo -- /usr/sbin/softwareupdate --install "$update_label"

# Open Xcode's native App Store update page.
tooling-xcode-update-page:
    mas open 497799835

# Accept the Xcode/SDK agreement only after explicit approval; PTY enables Touch ID.
tooling-xcode-license-accept:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -t 0 ]]; then
        printf '%s\n' 'Run in an interactive terminal (Codex exec_command: tty=true) so sudo can offer Touch ID.' >&2
        exit 1
    fi
    exec /usr/bin/sudo -- /usr/bin/xcodebuild -license accept

# Register the Homebrew JDK with macOS Java wrappers using interactive sudo.
tooling-java-register:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -t 0 ]]; then
        printf '%s\n' 'Run in an interactive terminal (Codex exec_command: tty=true) so sudo can offer Touch ID.' >&2
        exit 1
    fi
    test -d /opt/homebrew/opt/openjdk/libexec/openjdk.jdk
    exec /usr/bin/sudo -- /bin/ln -sfn /opt/homebrew/opt/openjdk/libexec/openjdk.jdk /Library/Java/JavaVirtualMachines/openjdk.jdk

# Ask Google's registered native updater for the latest served Chrome build.
tooling-chrome-upgrade:
    ~/Library/Google/GoogleSoftwareUpdate/GoogleSoftwareUpdate.bundle/Contents/Helpers/ksadmin --install --productid com.google.Chrome --user-initiated

gh-extensions-upgrade:
    gh extension upgrade --all

# Inspect or upgrade the standalone 1Password CLI, retaining the old binary.
tooling-op-check:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/20-1password-cli.sh --check

tooling-op-upgrade:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/20-1password-cli.sh --update

tooling-yo-upgrade:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/16-yo-install.sh

# Upgrade the signed Apple Calendar driver at its existing privacy-granted path.
tooling-calendar-upgrade:
    ~/.local/bin/CheICalMCP --self-update

# Upgrade the installed fish plugins and dprint formatter plugins.
tooling-fisher-upgrade:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/07-fisher-plugins.sh

tooling-dprint-upgrade:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/11-dprint-update.sh

# Apply a reviewed plugin commit plan while preserving configured version pins.
update-nvim-plugins plan:
    python3 scripts/update-nvim-plugins.py {{quote(plan)}}

# Install claude-swap if missing and apply only CodexBar's machine-local settings.
codexbar-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/22-codexbar.sh

# Apply Velja's primary browser and rules from scripts/data/velja.json (docs/velja.md).
velja-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/26-velja.sh

# Install the Spaceman tiling window manager (first install only) and link its CLI.
spaceman-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/28-spaceman.sh

# Install the Amp CLI with Amp's own installer, linked from ~/.local/bin.
amp-cli-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/27-amp-cli.sh

# Link HomeClaw's bundled HomeKit CLI into ~/.local/bin.
homeclaw-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/23-homeclaw.sh

# Recover HomeKit access after macOS recorded a refusal: clear the decision and
# relaunch in the foreground, the only place the permission prompt is shown.
homeclaw-permission-reset:
    #!/usr/bin/env bash
    set -euo pipefail
    osascript -e 'tell application "HomeClaw" to quit' >/dev/null 2>&1 || true
    for _ in $(seq 1 50); do
        pgrep -x HomeClaw >/dev/null || break
        sleep 0.2
    done
    if pgrep -x HomeClaw >/dev/null; then
        printf 'HomeClaw is still running; quit it and run this again.\n' >&2
        exit 1
    fi
    tccutil reset Willow com.shahine.homeclaw
    open -a HomeClaw
    printf 'Allow HomeKit access in the prompt, then check: homeclaw-cli status\n'

# Install the pinned Matter controller from scripts/data/matter-server-version.txt.
matter-server-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/24-matter-server.sh

# Install the Codex plugins listed in scripts/data/codex-plugins.txt.
codex-plugins-setup:
    DOTFILES_ROOT="{{justfile_directory()}}" bash scripts/setup/after/25-codex-plugins.sh

# Build the bookmarks Chrome extension and install its native messaging host.
# Chrome loads the printed extension directory once through chrome://extensions.
bookmarks-chrome-setup:
    bookmarks chrome install

# Prepare the buildless Tab Presets extension at a stable path for Load unpacked.
tab-presets-setup:
    cd tools/tab-presets && bun run setup

# Prepare a changed version; the installed extension refreshes when next opened.
tab-presets-update:
    cd tools/tab-presets && bun run update

tab-presets-deps:
    cd tools/tab-presets && bun install --ignore-scripts

tab-presets-check:
    cd tools/tab-presets && bun run check

tab-presets-icons:
    cd tools/tab-presets && bun run icons

# Link only the editable Raycast workbench; imports/registration happen in Raycast.
raycast-setup:
    #!/usr/bin/env bash
    set -euo pipefail
    raycast_source="{{justfile_directory()}}/home/.config/raycast/workbench"
    raycast_target="$HOME/.config/raycast/workbench"
    mkdir -p "$(dirname "$raycast_target")"
    if [[ -L "$raycast_target" && "$(readlink "$raycast_target")" == "$raycast_source" ]]; then
        printf 'Raycast workbench is already linked.\n'
    elif [[ -e "$raycast_target" || -L "$raycast_target" ]]; then
        printf 'Refusing to replace existing path: %s\n' "$raycast_target" >&2
        exit 1
    else
        ln -s "$raycast_source" "$raycast_target"
        printf 'Linked %s\n' "$raycast_target"
    fi
    printf 'Activation steps: %s/README.md\n' "$raycast_target"

# Verify Git Cleanup in isolated temporary Git repositories.
git-cleanup-check *args:
    cd "{{justfile_directory()}}/home/.claude/skills/git-cleanup" && vp exec node scripts/verify.mjs {{args}}

# Check cloud agent-home installation in an isolated temporary home.
cloud-install-check:
    #!/usr/bin/env bash
    set -euo pipefail
    repo_root="{{justfile_directory()}}"
    agent_test_home="$(mktemp -d)"
    trap 'rm -rf "$agent_test_home"' EXIT
    HOME="$agent_test_home" bash "$repo_root/cloud/install.sh"
    for skills in .claude/skills .agents/skills .codex/skills; do
        for skill in "$agent_test_home/$skills"/*; do
            [[ -L "$skill" && -f "$skill/SKILL.md" ]] || { printf 'Broken skill: %s\n' "$skill" >&2; exit 1; }
        done
        while IFS= read -r name || [[ -n "$name" ]]; do
            [[ -z "$name" || "$name" == \#* ]] && continue
            target="$agent_test_home/$skills/$name"
            [[ ! -e "$target" && ! -L "$target" ]] || { printf 'Excluded skill: %s\n' "$target" >&2; exit 1; }
        done < "$repo_root/cloud/skills-exclude.txt"
    done
    [[ -f "$agent_test_home/.claude/CLAUDE.md" && -f "$agent_test_home/.codex/AGENTS.md" ]]
    printf 'PASS: cloud-install-check\n'

# Make a skill folder in another checkout (Heartbeat's shared skills, say) a
# user-level skill: a tracked link in home/.claude/skills, which Claude Code
# reads as ~/.claude/skills and Codex through ~/.agents/skills. Safe to rerun.
# A cloud sandbox without that checkout skips the link (cloud/install.sh).
skill-link source:
    #!/usr/bin/env bash
    set -euo pipefail
    source="$(cd "{{source}}" && pwd -P)"
    [[ -f "$source/SKILL.md" ]] || { printf 'No SKILL.md in %s\n' "$source" >&2; exit 1; }
    name="$(basename "$source")"
    target="{{justfile_directory()}}/home/.claude/skills/$name"
    if [[ -L "$target" ]]; then
      if [[ "$(readlink "$target")" == "$source" ]]; then printf 'Already linked: %s\n' "$name"; exit 0; fi
      printf 'Relinking %s (was %s)\n' "$name" "$(readlink "$target")"
      rm "$target"
    elif [[ -e "$target" ]]; then
      printf '%s is a skill folder in dotfiles; give the skill one home first\n' "$target" >&2
      exit 1
    fi
    ln -s "$source" "$target"
    printf 'Linked %s -> %s\n' "$name" "$source"

# List the user-level skills linked from other checkouts, and any that don't resolve.
skill-links:
    #!/usr/bin/env bash
    set -euo pipefail
    status=0
    for link in "{{justfile_directory()}}"/home/.claude/skills/*; do
      [[ -L "$link" ]] || continue
      target="$(readlink "$link")"
      [[ "$target" == /* ]] || continue
      if [[ -f "$link/SKILL.md" ]]; then
        printf '%-24s %s\n' "$(basename "$link")" "$target"
      else
        printf '%-24s %s (does not resolve)\n' "$(basename "$link")" "$target"
        status=1
      fi
    done
    exit "$status"

# Validate one skill's frontmatter and unfinished scaffold markers.
skill-check skill:
    uv run --quiet --no-project --with pyyaml python "{{justfile_directory()}}/home/.codex/skills/.system/skill-creator/scripts/quick_validate.py" "{{skill}}"

# Refresh shared msgvault skills, restore TypeSafe guidance, and remove duplicates.
msgvault-skills-sync:
    home/.local/bin/msgvault-sign --skills-only

# Restore a sealed skills backup; refuses to overwrite subsequent edits.
skills-restore backup_dir:
    python3 "{{backup_dir}}/restore.py" --apply

lua-check: lua-lint lua-lsp-check lua-fmt-check

lua-lint:
    selene {{ lua_paths }}

lua-ci:
    bash scripts/ci/lua-ci.sh

lua-check-staged:
    bash scripts/git-hooks/check-staged-lua.sh

lua-lsp-check:
    lua-language-server --check . --configpath .luarc.json --checklevel=Warning

lua-fmt-check:
    stylua --check {{ lua_paths }}

lua-fmt:
    stylua {{ lua_paths }}

# Sync VS Code extensions from scripts/data/vscode-extensions.txt manifest.
# Installs anything missing; skips already-installed; loudly warns on local
# (jasonkuhrt.*) extensions which need manual builds.
vscode-extensions-sync:
    DOTFILES_ROOT="$PWD" bash scripts/setup/after/15-vscode-extensions.sh

# Export current VS Code extensions to the manifest. Run after installing
# new extensions to keep the dotfiles canonical list in sync.
vscode-extensions-export:
    code --list-extensions | sort > scripts/data/vscode-extensions.txt
    @printf 'Wrote scripts/data/vscode-extensions.txt (%s extensions)\n' "$(wc -l < scripts/data/vscode-extensions.txt | tr -d ' ')"

# Installs key-binder at the version the config pins. Pass `--check` for a dry run.
# Emit every editor's keymap (VS Code, Neovim, Obsidian, Zed) from ~/.config/key-binder/config.ts
key-binder-sync *args:
    cd home/.config/key-binder && bun install --silent --no-save && ./node_modules/.bin/key-binder sync {{args}}

# Headless smoke test of nvim config. Verifies init.lua + lazy + plugins load
# cleanly with no errors on stderr. Exits 0 on success, 1 on errors.
# Note: only tests terminal mode (vim.g.vscode unset). VS Code mode requires
# vscode-neovim's runtime; verify interactively in VS Code.
nvim-smoke:
    #!/usr/bin/env bash
    set -euo pipefail

    err_log="$(mktemp)"
    trap 'rm -f "$err_log"' EXIT

    # Boot nvim, register VeryLazy autocmd to quit once plugins are loaded,
    # capture stderr separately. Timeout via background kill in case something hangs.
    nvim --headless \
        -c "lua vim.api.nvim_create_autocmd('User', {pattern='VeryLazy', once=true, callback=function() vim.cmd('qa') end})" \
        > /dev/null 2> "$err_log" &
    nvim_pid=$!
    ( sleep 15 && kill $nvim_pid 2>/dev/null ) &
    timeout_pid=$!
    wait $nvim_pid 2>/dev/null || true
    kill $timeout_pid 2>/dev/null || true

    if grep -qiE "(error|fail|^E[0-9]+:)" "$err_log"; then
        printf 'FAIL: errors during nvim load:\n' >&2
        cat "$err_log" >&2
        exit 1
    fi

    printf 'PASS: nvim config loads cleanly (terminal mode)\n'

fish-check:
    #!/usr/bin/env bash
    set -euo pipefail

    fish_cfg="$PWD/home/.config/fish/config.fish"
    modules_dir="$PWD/home/.config/fish/modules"
    gco_completion="$PWD/home/.config/fish/completions/gco.fish"

    fish -n "$fish_cfg"
    for module in "$modules_dir"/*.fish; do fish -n "$module"; done
    fish -n "$gco_completion"

    # Load the modules the way config.fish does, without the live config, so one module
    # redefining another's function fails here instead of silently in a shell.
    fish --no-config -c "for f in \"$modules_dir\"/*.fish; source \$f; end; source \"$gco_completion\"
        for fn in gco __dotfiles_git_default_branch __dotfiles_git_guardrail _git_dashboard; functions -q \$fn; or exit 1; end
        test (functions --details git) = \"$modules_dir/git.fish\"; or exit 1
        complete -C 'gco ' >/dev/null; or exit 1
        complete -C 'git learn ' >/dev/null; or exit 1"

    printf 'PASS: fish-check\n'

git-learn-check:
    #!/usr/bin/env bash
    set -euo pipefail

    git_learn="$PWD/home/.local/bin/git-learn"
    git_cheat="$PWD/home/.local/bin/git-cheat"

    bash -n "$git_learn"
    bash -n "$git_cheat"

    PATH="$PWD/home/.local/bin:$PATH" git learn overview >/dev/null
    PATH="$PWD/home/.local/bin:$PATH" git learn switch >/dev/null
    PATH="$PWD/home/.local/bin:$PATH" git learn force >/dev/null
    PATH="$PWD/home/.local/bin:$PATH" git cheat config >/dev/null

    printf 'PASS: git-learn-check\n'

git-guardrail-check:
    #!/usr/bin/env bash
    set -euo pipefail

    modules_dir="$PWD/home/.config/fish/modules"
    for module in "$modules_dir"/*.fish; do fish -n "$module"; done

    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    cd "$tmpdir"

    git init -b main >/dev/null 2>&1
    git config user.name test
    git config user.email test@example.com
    git commit --allow-empty -m init >/dev/null 2>&1
    git switch -c feature/test >/dev/null 2>&1

    # Load every module the way config.fish does, without the live config, so a module
    # shadowing the wrapper fails here. The dashboard is stubbed: this checks dispatch.
    load="for f in \"$modules_dir\"/*.fish; source \$f; end; function _git_dashboard; echo DASHBOARD; end"
    guarded() { DOTFILES_GIT_GUARDRAILS_FORCE=1 fish --no-config -c "$load; $1" 2>&1 || true; }
    expect_blocked() {
        local out; out="$(guarded "$1")"
        printf '%s\n' "$out" | grep -qF "Blocked: \`git $2\` is disabled" || { printf 'FAIL: not blocked: %s\n%s\n' "$1" "$out" >&2; exit 1; }
        printf '%s\n' "$out"
    }
    expect_allowed() {
        local out; out="$(guarded "$1")"
        if printf '%s\n' "$out" | grep -qF 'Blocked:'; then printf 'FAIL: blocked: %s\n%s\n' "$1" "$out" >&2; exit 1; fi
    }

    [ "$(fish --no-config -c "$load; functions --details git")" = "$modules_dir/git.fish" ]
    [ "$(guarded 'git')" = "DASHBOARD" ]

    expect_blocked 'git checkout main' checkout | grep -qF 'git switch main'
    expect_blocked 'git -C . checkout main' checkout >/dev/null
    expect_blocked 'git -c core.pager=cat --no-pager checkout main' checkout >/dev/null
    expect_blocked 'git push --force origin feature/test' 'push --force' | grep -qF 'git pf origin feature/test'
    expect_blocked 'git push -f origin feature/test' 'push --force' >/dev/null
    expect_blocked 'git push -fu origin feature/test' 'push --force' | grep -qF 'git push --force-with-lease -u origin feature/test'
    expect_blocked 'git push origin +feature/test' 'push --force' | grep -qF 'git push --force-with-lease origin feature/test'
    expect_blocked 'git -C . push --force origin feature/test' 'push --force' >/dev/null
    expect_blocked 'git reset --hard HEAD~1' 'reset --hard' | grep -qF 'git reset --soft HEAD~1'
    expect_blocked 'git -C . reset --hard HEAD' 'reset --hard' >/dev/null

    expect_allowed 'git push --force-with-lease origin feature/test'
    expect_allowed 'git -c color.ui=never --no-pager log --oneline -1'
    expect_allowed 'git reset --soft HEAD'
    expect_allowed 'git switch -q main'

    # The escape hatch and non-interactive shells run git unguarded.
    [ "$(guarded 'command git checkout -q feature/test; command git branch --show-current')" = "feature/test" ]
    [ "$(fish --no-config -c "$load; git checkout -q main; command git branch --show-current")" = "main" ]

    printf 'PASS: git-guardrail-check\n'

git-maintenance-check:
    #!/usr/bin/env bash
    set -euo pipefail

    # The script resolves the repo through git, which canonicalizes symlinks. Do the same,
    # or the comparison below fails whenever just runs through the ~/dotfiles symlink.
    repo_root="$(git rev-parse --show-toplevel)"
    script="$repo_root/scripts/setup/after/12-git-maintenance.sh"
    fake_launchctl="$repo_root/scripts/tests/fake-launchctl.sh"

    bash -n "$script"
    bash -n "$fake_launchctl"

    tmp_home="$(mktemp -d)"
    trap 'rm -rf "$tmp_home"' EXIT

    # `git maintenance start` bootstraps launchd jobs in the real user domain. Give it a
    # stub: otherwise this check re-registers org.git-scm.git.* against this temp HOME and
    # leaves the user's jobs pointing at plists that vanish with it.
    mkdir -p "$tmp_home/bin"
    cp "$fake_launchctl" "$tmp_home/bin/launchctl"
    chmod +x "$tmp_home/bin/launchctl"
    launchctl_log="$tmp_home/launchctl.log"

    HOME="$tmp_home" DOTFILES_ROOT="$repo_root" PATH="$tmp_home/bin:$PATH" \
        LAUNCHCTL_TEST_LOG="$launchctl_log" bash "$script" >/dev/null

    registered_repo="$(git config --file "$tmp_home/.config/git/local.gitconfig" --get-all maintenance.repo)"
    [ "$registered_repo" = "$repo_root" ]

    # The stub handled the scheduling, not the real launchctl.
    [ -s "$launchctl_log" ]

    # The user's own jobs still point at their own plists.
    for label in hourly daily weekly; do
        loaded="$(launchctl print "gui/$(id -u)/org.git-scm.git.$label" 2>/dev/null | awk '/^[[:space:]]*path = /{print $3; exit}')"
        case "$loaded" in
            ""|"$HOME/Library/LaunchAgents/org.git-scm.git.$label.plist") ;;
            *) printf 'FAIL: org.git-scm.git.%s points at %s\n' "$label" "$loaded" >&2; exit 1 ;;
        esac
    done

    printf 'PASS: git-maintenance-check\n'

git-dx-check: fish-check git-learn-check git-guardrail-check git-maintenance-check
    @true

codex-cmux-check:
    #!/usr/bin/env bash
    set -euo pipefail

    wrapper="$PWD/home/.local/bin/codex-cmux"
    syncer="$PWD/home/.local/libexec/codex/codex-tab-sync"
    fake_codex="$PWD/scripts/tests/fake-codex.sh"

    bash -n "$wrapper"
    bash -n "$syncer"
    bash -n "$fake_codex"

    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT

    cmux="$tmpdir/cmux"
    cp "$PWD/scripts/tests/fake-cmux.sh" "$cmux"
    chmod +x "$cmux"

    log="$tmpdir/cmux.log"
    state="$tmpdir/state.json"
    argv_log="$tmpdir/codex.argv"
    touch "$log" "$state"

    code_home="$tmpdir/codex-home"
    mkdir -p "$code_home/log" "$code_home/shell_snapshots" "$code_home/sessions/2026/03/09"
    : > "$code_home/log/codex-tui.log"
    : > "$code_home/session_index.jsonl"

    wait_for_log() {
        local pattern="$1"
        local attempt
        for attempt in $(seq 1 20); do
            if grep -q "$pattern" "$log"; then
                return 0
            fi
            sleep 0.1
        done
        printf 'missing log pattern: %s\n' "$pattern" >&2
        cat "$log" >&2
        return 1
    }

    CODEX2_REAL_BIN="$fake_codex" \
    CODEX2_CODEX_HOME="$code_home" \
    CODEX2_TEST_MODE=new \
    CODEX2_TEST_SESSION_ID=019cfeed-0000-7000-8000-000000000001 \
    CODEX2_TEST_CWD="$PWD" \
    CODEX2_TEST_INITIAL_TITLE="Start topic" \
    CODEX2_TEST_RENAMED_TITLE="Renamed topic" \
    CODEX2_TEST_ARGV_LOG="$argv_log" \
    CC_CMUX_CMUX_BIN="$cmux" \
    CC_CMUX_TEST_LOG="$log" \
    CC_CMUX_TEST_STATE="$state" \
    CMUX_WORKSPACE_ID=workspace:1 \
    CMUX_SURFACE_ID=surface:7 \
    "$wrapper" >/dev/null 2>&1

    grep -q '^--dangerously-bypass-approvals-and-sandbox$' "$argv_log"
    wait_for_log 'rename-tab --workspace workspace:1 --surface surface:7 --title Start topic'
    wait_for_log 'rename-tab --workspace workspace:1 --surface surface:7 --title Renamed topic'

    : > "$log"
    : > "$code_home/log/codex-tui.log"
    : > "$code_home/session_index.jsonl"

    resume_id="019cfeed-0000-7000-8000-000000000002"
    printf '{"timestamp":"2026-03-09T20:30:00Z","type":"session_meta","payload":{"id":"%s","cwd":"%s"}}\n' "$resume_id" "$PWD" \
        > "$code_home/sessions/2026/03/09/test-$resume_id.jsonl"
    touch "$code_home/shell_snapshots/$resume_id.sh"
    printf '{"id":"%s","thread_name":"Existing topic","updated_at":"2026-03-09T20:30:00Z"}\n' "$resume_id" \
        >> "$code_home/session_index.jsonl"

    CODEX2_REAL_BIN="$fake_codex" \
    CODEX2_CODEX_HOME="$code_home" \
    CODEX2_TEST_MODE=resume \
    CODEX2_TEST_SESSION_ID="$resume_id" \
    CODEX2_TEST_CWD="$PWD" \
    CODEX2_TEST_RENAMED_TITLE="Resume renamed" \
    CODEX2_TEST_ARGV_LOG="$argv_log" \
    CC_CMUX_CMUX_BIN="$cmux" \
    CC_CMUX_TEST_LOG="$log" \
    CC_CMUX_TEST_STATE="$state" \
    CMUX_WORKSPACE_ID=workspace:1 \
    CMUX_SURFACE_ID=surface:7 \
    "$wrapper" resume --last >/dev/null 2>&1

    grep -q '^--dangerously-bypass-approvals-and-sandbox$' "$argv_log"
    wait_for_log 'rename-tab --workspace workspace:1 --surface surface:7 --title Existing topic'
    wait_for_log 'rename-tab --workspace workspace:1 --surface surface:7 --title Resume renamed'

    printf 'PASS: codex-cmux-check\n'

# Verify the Claude account launchers against a fake claude in a temporary HOME.
claude-account-check:
    #!/usr/bin/env bash
    set -euo pipefail

    functions="$PWD/home/.config/fish/functions"
    fake_claude="$PWD/scripts/tests/fake-claude.sh"

    fish -n "$functions/claude.fish"
    fish -n "$functions/claude-account.fish"
    fish -n "$functions/claude-default.fish"
    bash -n "$fake_claude"

    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT

    home="$tmpdir/home"
    hub="$home/.claude.json"
    one="$home/.claude-1/.claude.json"
    three="$home/.claude-3/.claude.json"
    mkdir -p "$tmpdir/bin" "$home/.claude" "$home/.local/bin"
    cp "$fake_claude" "$home/.local/bin/claude"
    printf '%s\n' '{"userID":"hub","mcpServers":{"shared":{"type":"stdio","command":"a"}}}' > "$hub"

    fail() {
        printf 'FAIL: claude-account-check: %s\n' "$1" >&2
        exit 1
    }
    fish_run() {
        HOME="$home" XDG_CONFIG_HOME="$home/.config" PATH="$tmpdir/bin:$PATH" \
            fish --no-config -c 'for file in $argv[1]/claude{,-account,-default}.fish; source $file; end; eval $argv[2]' "$functions" "$1"
    }
    account() {
        fish_run "claude-account $*"
    }
    direct() {
        CLAUDE_CONFIG_DIR="$home/.claude-$1" "$home/.local/bin/claude" "${@:2}"
    }
    # The binary with no CLAUDE_CONFIG_DIR, as the desktop app runs it: it edits the hub.
    on_hub() {
        env -u CLAUDE_CONFIG_DIR HOME="$home" "$home/.local/bin/claude" "$@"
    }
    expect() {
        local got
        got="$(jq -c '.mcpServers | keys' "$2")"
        [ "$got" = "$3" ] || fail "$1: ${2#"$home/"} has $got, want $3"
    }

    # A new account starts with the hub's servers and none of its identity. Account 2 too
    # gets a directory of its own: the hub's identity is whatever the desktop app wrote.
    account 1
    account 3
    expect 'seed' "$one" '["shared"]'
    [ "$(jq -r .userID "$one")" = null ] || fail 'seed copied the hub identity'
    [ "$(account 2 where)" = "$home/.claude-2" ] || fail 'account 2 ran outside ~/.claude-2'
    expect 'seed' "$home/.claude-2/.claude.json" '["shared"]'
    direct 1 identify one

    # An add under one account reaches the hub at exit and the next account at launch.
    account 1 mcp add added b
    expect 'add' "$one" '["added","shared"]'
    expect 'add' "$hub" '["added","shared"]'
    account 3
    expect 'add' "$three" '["added","shared"]'

    # A change no launcher saw exit, such as an agent calling the binary mid-session,
    # survives the next launch of that account.
    direct 1 mcp add unsynced c
    account 1
    expect 'unsynced add' "$one" '["added","shared","unsynced"]'
    expect 'unsynced add' "$hub" '["added","shared","unsynced"]'

    # A removal travels the same way, and so does a change the desktop app makes on the hub.
    account 3 mcp remove shared
    on_hub mcp add hubside d
    account 1
    expect 'remove and hub add' "$one" '["added","hubside","unsynced"]'

    # Changes on both sides at once are both kept.
    direct 1 mcp add left e
    on_hub mcp add right f
    account 1
    expect 'both sides' "$one" '["added","hubside","left","right","unsynced"]'
    expect 'both sides' "$hub" '["added","hubside","left","right","unsynced"]'

    # Identity stays put, the agreed list is private, and claude's exit status comes back.
    [ "$(jq -r .userID "$hub")" = hub ] || fail 'the hub lost its identity'
    [ "$(jq -r .userID "$one")" = one ] || fail 'account 1 lost its identity'
    [ "$(stat -f %Lp "$home/.claude-1/mcp-synced.json")" = 600 ] || fail 'mcp-synced.json is readable by others'
    status=0
    account 1 exit 7 || status=$?
    [ "$status" = 7 ] || fail "exit status was $status, want 7"

    # Plain claude follows claude-default, and lands on account 2 until one is set.
    # Every account opens URLs through the sign-in helper; only account 3's sign-in goes to Safari.
    helper="$home/.local/bin/claude-sign-in-browser"
    for n in 1 2 3; do
        want="$helper default"
        [ "$n" = 3 ] && want="$helper Safari"
        got="$(account "$n" browser)"
        [ "$got" = "$want" ] || fail "account $n opens URLs with '$got', want '$want'"
    done
    [ "$(fish_run 'claude where')" = "$home/.claude-2" ] || fail 'plain claude did not default to account 2'
    [ "$(fish_run 'claude-default 3; claude where')" = "$home/.claude-3" ] || fail 'plain claude ignored claude-default'

    # Another shell's plain claude reaches the same choice through the shim.
    # The fish runs above made an empty functions directory; the shim's fish needs the real ones.
    rm -rf "$home/.config/fish/functions"
    ln -s "$functions" "$home/.config/fish/functions"
    # fish_run's --no-config keeps universal variables in memory, so set the default where they persist.
    HOME="$home" XDG_CONFIG_HOME="$home/.config" fish -c 'claude-default 3'
    shim_where="$(HOME="$home" XDG_CONFIG_HOME="$home/.config" PATH="$PWD/home/.local/shims:$tmpdir/bin:$PATH" sh -c 'claude where' 2>/dev/null)"
    [ "$shim_where" = "$home/.claude-3" ] || fail "the shim took ${shim_where:-nothing}, want $home/.claude-3"

    # On auto, plain claude takes the account to finish next: of those with quota left, the one
    # whose week resets soonest. A row with no usage or no launcher alias is skipped.
    meter="$tmpdir/meter.json"
    printf '#!/bin/sh\ncat "%s"\n' "$meter" > "$tmpdir/bin/cswap-meter"
    chmod +x "$tmpdir/bin/cswap-meter"
    row() {
        jq -cn --arg alias "$1" --argjson five "$2" --argjson week "$3" --arg reset "${4:-}" \
            '{alias: $alias, usage: {fiveHour: {pct: $five}, sevenDay: ({pct: $week} + if $reset == "" then {} else {resetsAt: $reset} end) } }'
    }
    meter() {
        jq -cs '{schemaVersion: 1, accounts: .}' > "$meter"
    }
    auto() {
        fish_run 'claude-default auto; claude where' 2>/dev/null
    }
    expect_auto() {
        [ "$(auto)" = "$2" ] || fail "auto, $1: took $(auto), want $2"
    }
    {
        row claude1 14 4 2026-10-14T07:00:00+00:00
        row claude2 0 100 2026-10-11T09:59:59+00:00
        row claude3 8 50 2026-10-12T07:00:00+00:00
        row elsewhere 0 0 2026-10-10T00:00:00+00:00
        row claude4 0 0 2026-10-10T00:00:00+00:00 | jq -c '.usage = null'
    } | meter
    expect_auto 'soonest reset with quota left' "$home/.claude-3"
    {
        row claude1 14 4 2026-10-14T07:00:00+00:00
        row claude3 100 50 2026-10-12T07:00:00+00:00
    } | meter
    expect_auto 'five-hour limit reached on the soonest' "$home/.claude-1"
    {
        row claude1 0 0
        row claude3 8 50 2026-10-12T07:00:00+00:00
    } | meter
    expect_auto 'a week that has not started goes last' "$home/.claude-3"
    {
        row claude1 0 100 2026-10-14T07:00:00+00:00
        row claude3 0 100 2026-10-12T07:00:00+00:00
    } | meter
    expect_auto 'every account at its limit' "$home/.claude-3"
    rm "$meter"
    expect_auto 'no usage figures' "$home/.claude-2"

    # A config that lost its server list was reset, not emptied on purpose: it gets the list
    # back, and the loss is not replayed onto the other side.
    forget() {
        jq 'del(.mcpServers)' "$1" > "$1.new" && mv "$1.new" "$1"
    }
    forget "$one"
    account 1
    expect 'account reset' "$one" '["added","hubside","left","right","unsynced"]'
    expect 'account reset' "$hub" '["added","hubside","left","right","unsynced"]'
    forget "$hub"
    account 1
    expect 'hub reset' "$hub" '["added","hubside","left","right","unsynced"]'

    # Removing every server on purpose leaves an empty list behind, and that does travel.
    for name in added hubside left right unsynced; do
        account 1 mcp remove "$name"
    done
    expect 'remove all' "$hub" '[]'
    account 1 mcp add last g

    # An unreadable hub skips the sync; it does not read as every server having been removed.
    : > "$hub"
    account 1
    expect 'empty hub' "$one" '["last"]'
    [ ! -s "$hub" ] || fail 'an empty hub was written to'

    printf 'PASS: claude-account-check\n'

# Exercise Antigravity profiles, quota routing, and CodexBar's account labels with a fake agy.
agy-account-check:
    #!/usr/bin/env bash
    set -euo pipefail

    functions="$PWD/home/.config/fish/functions"
    shims="$PWD/home/.local/shims"
    fake_agy="$PWD/scripts/tests/fake-agy.sh"
    for function in "$functions"/agy*.fish; do
        fish -n "$function"
    done
    for shim in "$shims"/agy* "$fake_agy"; do
        sh -n "$shim"
    done

    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    unset AGY_ACCOUNT_HOME AGY_ACP_FORCE_FILE_STORAGE AGY_CLI_FORCE_FILE_TOKEN_STORAGE \
        ANTIGRAVITY_APP_DATA_DIR ANTIGRAVITY_GEMINI_DIR GEMINI_HOME SSH_TTY
    export HOME="$tmpdir/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    export AGY_ACCOUNT_BIN="$fake_agy"
    export PATH="$shims:$PATH"
    mkdir -p "$XDG_CONFIG_HOME/fish" "$HOME/.gemini/config/skills" "$HOME/.local"
    ln -s "$shims" "$HOME/.local/shims"
    ln -s "$PWD/home/.local/libexec" "$HOME/.local/libexec"
    ln -s "$functions" "$XDG_CONFIG_HOME/fish/functions"
    touch "$HOME/.gemini/AGENTS.md"

    fail() {
        printf 'FAIL: agy-account-check: %s\n' "$1" >&2
        exit 1
    }
    expect_where() {
        local label="$1" want="$2" got
        shift 2
        got="$("$@")" || fail "$label exited with $?"
        [ "$got" = "$want" ] || fail "$label: got $got, want $want"
    }

    # T3 instance N's profile hash: SHA-256 of `antigravity` (account 1) or `antigravityN`.
    t3_hash=(
        [1]=ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32
        [2]=8d5e93f3d782c7f8eb3441043b8610de34a13d6d25dcbf9d9ec6f713b9ad3742
        [3]=2b1d6246d63bd2bf36f86ee425a88aa742e67fad2374896a2ac89327ec63747c
        [4]=0354a39f93da6d471488adf13626fc79731e036efd1e43b47c49f471d395b207
    )
    accounts="${!t3_hash[*]}"
    found="$(cd "$shims" && printf '%s\n' agy[1-9] | sed 's/^agy//' | paste -sd ' ' -)"
    [ "$found" = "$accounts" ] || fail "shims for accounts $found, hashes for $accounts"
    found="$(cd "$functions" && printf '%s\n' agy[1-9].fish | sed 's/^agy//; s/[.]fish$//' | paste -sd ' ' -)"
    [ "$found" = "$accounts" ] || fail "fish functions for accounts $found, hashes for $accounts"

    one="$HOME/.agy-1"
    two="$HOME/.agy-2"
    t3="$HOME/.t3/userdata/providers/antigravity"
    t3_one="$t3/${t3_hash[1]}/antigravity-acp"
    t3_two="$t3/${t3_hash[2]}/antigravity-acp"

    expect_where 'default account' "$one|1|" fish -c 'agy where'
    for n in $accounts; do
        expect_where "pinned fish account $n" "$HOME/.agy-$n|1|" fish -c "agy$n where"
        expect_where "pinned sh account $n" "$HOME/.agy-$n|1|" sh -c "agy$n where"
        gemini="$HOME/.agy-$n/.gemini"
        [ "$(readlink "$gemini/AGENTS.md")" = "$HOME/.gemini/AGENTS.md" ] || fail "account $n lacks shared rules"
        [ "$(readlink "$gemini/config/skills")" = "$HOME/.gemini/config/skills" ] || fail "account $n lacks shared skills"
        [ "$(readlink "$gemini/antigravity-cli")" = "$t3/${t3_hash[$n]}/antigravity-acp" ] ||
            fail "account $n points at the wrong T3 instance"
    done
    expect_where 'nested shim uses the original account root' "$two|1|" \
        env -u XDG_CONFIG_HOME HOME="$one" AGY_ACCOUNT_HOME="$HOME" agy2 where

    fish -c 'agy-default 2'
    expect_where 'default persisted across shells' "$two|1|" sh -c 'agy where'
    [ "$(sh -c 'agy2 args "$@"' -- 'one two' '--three')" = $'<one two>\n<--three>' ] || fail 'shim changed arguments'
    status=0
    sh -c 'agy2 exit 7' || status=$?
    [ "$status" = 7 ] || fail 'shim changed exit status'

    printf 'fixture before replacement\n' > "$t3_one/antigravity-oauth-token"
    printf 'fixture after replacement\n' > "$one/.gemini/antigravity-cli/token.new"
    mv "$one/.gemini/antigravity-cli/token.new" "$one/.gemini/antigravity-cli/antigravity-oauth-token"
    printf 'fixture after replacement\n' | cmp -s - "$t3_one/antigravity-oauth-token" || fail 'atomic replacement missed T3'
    [ ! -e "$t3_two/antigravity-oauth-token" ] || fail 'account 1 write reached account 2'

    expect_where 'T3 acp passes through with real HOME' "$tmpdir/t3home|/tmp/g||/tmp/a|acp --gemini-dir /tmp/g" \
        env HOME="$tmpdir/t3home" GEMINI_HOME=/tmp/g ANTIGRAVITY_APP_DATA_DIR=/tmp/a agy acp --gemini-dir /tmp/g
    [ ! -e "$tmpdir/t3home/.agy-1" ] || fail 'acp created .agy-1 profile'
    expect_where 'T3 acp without profile env passes through' "$tmpdir/t3home||||acp --stdio" \
        env HOME="$tmpdir/t3home" agy acp --stdio
    expect_where 'T3 AGY_ACP_FORCE_FILE_STORAGE passes through shim' "$tmpdir/t3home|1|" \
        env HOME="$tmpdir/t3home" AGY_ACP_FORCE_FILE_STORAGE=1 AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 agy where
    expect_where 'explicit GEMINI_HOME passes through shim' "$tmpdir/t3home|1|" \
        env HOME="$tmpdir/t3home" GEMINI_HOME=/tmp/g AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 agy where
    expect_where 'explicit --app-data-dir passes through shim' "$tmpdir/t3home|1|" \
        env HOME="$tmpdir/t3home" AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 agy where --app-data-dir=/tmp/a
    expect_where 'explicit GEMINI_HOME passes through fish' "$tmpdir/t3home|1|" \
        env HOME="$tmpdir/t3home" GEMINI_HOME=/tmp/g AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 fish -c 'agy where'
    expect_where 'T3 acp passes through fish' "$tmpdir/t3home||||acp --stdio" \
        env HOME="$tmpdir/t3home" fish -c 'agy acp --stdio'
    [ ! -e "$tmpdir/t3home/.agy-1" ] || fail 'pass-through created .agy-1 profile'

    usage() {
        jq -cn --arg reset "$1" --argjson week "$2" --argjson short "$3" '
            {status: "SUCCESS", command: {name: "usage", data: {groups: [
                {name: "Gemini Models", buckets: [
                    {id: "gemini-weekly", window: "weekly", remaining_fraction: $week, reset_time: $reset},
                    {id: "gemini-5h", window: "5h", remaining_fraction: $short}
                ]}
            ]}}}'
    }

    fish -c 'agy-default auto'
    usage 2099-12-02T12:00:00Z 0.20 0.50 > "$t3_one/usage.json"
    expect_where 'only account 1 signed in' "$one|1|" agy where
    printf 'other fixture\n' > "$t3_two/antigravity-oauth-token"
    usage 2099-12-01T12:00:00Z 0.25 0.10 > "$t3_two/usage.json"
    expect_where 'earliest weekly reset' "$two|1|" agy where
    (
        probe="$tmpdir/codexbar-agy-usage-test"
        mkdir "$probe"
        touch "$probe/open"
        ln -s "$probe" "$tmpdir/alias"
        cd "$probe"
        export BROWSER="$tmpdir/alias/open"
        expect_where 'CodexBar version' '1.6.1' agy --version
        for n in 3 4; do
            profile="$t3/${t3_hash[$n]}/antigravity-acp"
            printf 'fixture\n' > "$profile/antigravity-oauth-token"
            usage 2099-12-03T12:00:00Z "0.$n" 1 | jq '
                .command.data.groups += [{name: "Claude and GPT models", buckets: [
                    {id: "3p-weekly", window: "weekly", remaining_fraction: 0.5}
                ]}]
            ' > "$profile/usage.json"
        done
        agy usage --json | jq -e '
            [.groups[].name] == ["agy1 Gemini", "agy2 Gemini", "agy3 Gemini", "agy3 C/G", "agy4 Gemini", "agy4 C/G"] and
            .groups[0].buckets[0].id == "agy1-gemini-weekly" and
            .groups[0].buckets[0].remaining_fraction == 0.2 and
            .groups[1].buckets[0].reset_time == "2099-12-01T12:00:00Z" and
            .groups[1].buckets[1].remaining_fraction == 0.1 and
            .groups[4].buckets[0].remaining_fraction == 0.4 and
            .groups[5].buckets[0].id == "agy4-3p-weekly"
        ' >/dev/null || fail 'CodexBar mixed account quotas'
        for n in 3 4; do
            rm "$t3/${t3_hash[$n]}/antigravity-acp/antigravity-oauth-token"
        done
        agy usage --json | jq -e '
            .groups[1].name == "agy2 Gemini" and .groups[2].name == "agy3" and .groups[2].buckets[0].disabled
        ' >/dev/null || fail 'CodexBar hid a missing account or dropped a working one'
        unset BROWSER
        agy usage --json | cmp -s - "$t3_two/usage.json" || fail 'ordinary usage lost auto selection'
    )
    usage 2099-12-01T12:00:00Z 0.25 0 > "$t3_two/usage.json"
    expect_where 'short window exhausted' "$one|1|" agy where
    usage 2099-12-01T12:00:00Z 0 0.10 > "$t3_two/usage.json"
    expect_where 'weekly window exhausted' "$one|1|" agy where
    usage 1970-01-01T00:00:00Z 1 1 > "$t3_two/usage.json"
    expect_where 'weekly window has not started' "$one|1|" agy where
    usage 2099-12-01T12:00:00Z 0 0 > "$t3_two/usage.json"
    usage 2099-12-02T12:00:00Z 0 0 > "$t3_one/usage.json"
    expect_where 'all accounts exhausted' "$two|1|" agy where
    printf '{invalid json\n' > "$t3_two/usage.json"
    rm "$t3_one/antigravity-oauth-token"
    expect_where 'only account 2 signed in, usage unavailable' "$two|1|" agy where
    if (cd "$tmpdir/codexbar-agy-usage-test" && BROWSER="$PWD/open" agy usage --json); then
        fail 'CodexBar reported success with no usable accounts'
    fi

    mkdir -p "$HOME/.agy-9/.gemini/antigravity-cli"
    if fish -c 'agy-account 9 where' >/dev/null 2>&1; then
        fail 'launcher accepted a pre-existing unshared app-data directory'
    fi

    printf 'PASS: agy-account-check\n'

# Exercise Codex shadow-home sync, quota routing, and explicit CODEX_HOME pass-through.
codex-account-check:
    #!/usr/bin/env bash
    set -euo pipefail

    functions="$PWD/home/.config/fish/functions"
    shims="$PWD/home/.local/shims"
    helper="$PWD/home/.local/libexec/codex/codex-account-helper"
    fake_codex="$PWD/scripts/tests/fake-codex-account.sh"

    for function in "$functions"/codex*.fish; do
        fish -n "$function"
    done
    for shim in "$shims"/codex "$shims"/codex[1-9] "$fake_codex"; do
        sh -n "$shim"
    done
    python3 -m py_compile "$helper"

    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    unset CODEX_HOME CODEX_ACCOUNT_HOME CODEX_ACCOUNT_BIN CODEX_ACCOUNT_HELPER \
        CODEX_ACCOUNT_USAGE_SOURCE CODEX_ACCOUNT_NOW
    export HOME="$tmpdir/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    export CODEX_ACCOUNT_BIN="$fake_codex"
    export CODEX_ACCOUNT_HELPER="$helper"
    export CODEX_ACCOUNT_USAGE_SOURCE=fixture
    export CODEX_ACCOUNT_NOW=1700000000
    export PATH="$shims:$PATH"
    mkdir -p "$XDG_CONFIG_HOME/fish" "$HOME/.codex/skills"
    ln -s "$functions" "$XDG_CONFIG_HOME/fish/functions"
    printf 'model = "gpt-6.3-astra"\n' > "$HOME/.codex/config.toml"
    printf '{"tokens":{}}\n' > "$HOME/.codex/auth.json"
    printf 'cache\n' > "$HOME/.codex/models_cache.json"
    printf 'extra\n' > "$HOME/.codex/models_cache.custom.json"
    mkdir -p "$HOME/.codex/log" "$HOME/.codex/memories" "$HOME/.codex/tmp" "$HOME/.codex/.tmp"
    touch "$HOME/.codex/.DS_Store" "$HOME/.codex/AGENTS.md" "$HOME/.codex/auth.lock"

    fail() {
        printf 'FAIL: codex-account-check: %s\n' "$1" >&2
        exit 1
    }
    expect_where() {
        local label="$1" want="$2" got
        shift 2
        got="$("$@")" || fail "$label exited with $?"
        [ "$got" = "$want" ] || fail "$label: got $got, want $want"
    }

    one="$HOME/.codex-1"
    two="$HOME/.codex-2"

    expect_where 'default account' "$one" fish -c 'codex where'
    for n in 1 2; do
        expect_where "pinned fish account $n" "$HOME/.codex-$n" fish -c "codex$n where"
        expect_where "pinned sh account $n" "$HOME/.codex-$n" sh -c "codex$n where"
        shadow="$HOME/.codex-$n"
        [ "$(readlink "$shadow/config.toml")" = "$HOME/.codex/config.toml" ] || fail "account $n lacks shared config.toml"
        [ "$(readlink "$shadow/AGENTS.md")" = "$HOME/.codex/AGENTS.md" ] || fail "account $n lacks shared AGENTS.md"
        [ "$(readlink "$shadow/skills")" = "$HOME/.codex/skills" ] || fail "account $n lacks shared skills"
        [ "$(readlink "$shadow/.tmp")" = "$HOME/.codex/.tmp" ] || fail "account $n lacks shared .tmp"
        for private in auth.json auth.lock models_cache.json models_cache.custom.json log memories tmp .DS_Store; do
            [ ! -L "$shadow/$private" ] || fail "account $n symlinked private/ignored $private"
        done
    done

    fish -c 'codex-default 2'
    expect_where 'default persisted across shells' "$two" sh -c 'codex where'
    [ "$(sh -c 'codex2 args "$@"' -- 'one two' '--three')" = $'<one two>\n<--three>' ] || fail 'shim changed arguments'
    status=0
    sh -c 'codex2 exit 7' || status=$?
    [ "$status" = 7 ] || fail 'shim changed exit status'

    # Explicit CODEX_HOME (T3 Code shadowHomePath, CodexBar) bypasses account selection.
    expect_where 'explicit CODEX_HOME passes through shim' "$tmpdir/custom" \
        env CODEX_HOME="$tmpdir/custom" sh -c 'codex where'
    expect_where 'explicit CODEX_HOME passes through fish' "$tmpdir/custom" \
        env CODEX_HOME="$tmpdir/custom" fish -c 'codex where'
    [ ! -e "$tmpdir/custom" ] || fail 'pass-through created custom CODEX_HOME'

    # Private auth.json symlink is rejected, matching T3 Code.
    mkdir -p "$HOME/.codex-9"
    ln -s "$HOME/.codex/auth.json" "$HOME/.codex-9/auth.json"
    if fish -c 'codex-account 9 where' >/dev/null 2>&1; then
        fail 'launcher accepted symlinked auth.json'
    fi
    rm -rf "$HOME/.codex-9"

    # Non-symlink conflict on a shared entry is rejected, matching T3 Code.
    mkdir -p "$HOME/.codex-8"
    printf 'conflict\n' > "$HOME/.codex-8/config.toml"
    if fish -c 'codex-account 8 where' >/dev/null 2>&1; then
        fail 'launcher accepted conflicting non-symlink config.toml'
    fi
    rm -rf "$HOME/.codex-8"

    # Auto selection: use it or lose it (soonest weekly reset with quota left).
    printf '{"tokens":{"access_token":"a","account_id":"1"}}\n' > "$one/auth.json"
    printf '{"tokens":{"access_token":"b","account_id":"2"}}\n' > "$two/auth.json"
    usage() {
        printf '{"rate_limit":{"allowed":%s,"limit_reached":%s,"primary_window":{"used_percent":%s,"limit_window_seconds":604800,"reset_at":%s},"secondary_window":null}}\n' \
            "$1" "$2" "$3" "$4"
    }
    fish -c 'codex-default auto'
    usage false true 100 1700100000 > "$one/usage.json"
    usage true false 0 1700200000 > "$two/usage.json"
    expect_where 'skips exhausted account 1 for account 2' "$two" sh -c 'codex where'

    usage true false 40 1700100000 > "$one/usage.json"
    usage true false 10 1700200000 > "$two/usage.json"
    expect_where 'picks soonest weekly reset among eligible' "$one" sh -c 'codex where'

    usage false true 100 1700200000 > "$one/usage.json"
    usage false true 100 1700100000 > "$two/usage.json"
    expect_where 'picks soonest reset when all exhausted' "$two" sh -c 'codex where'

    printf '{invalid\n' > "$one/usage.json"
    rm "$one/auth.json"
    printf '{invalid\n' > "$two/usage.json"
    expect_where 'falls back to first signed-in account when usage unavailable' "$two" sh -c 'codex where'

    printf 'PASS: codex-account-check\n'

file-ops-test:
    #!/usr/bin/env bash
    set -euo pipefail

    plugin_root="$PWD/{{ file_ops_plugin_path }}"
    plenary="${PLENARY_PATH:-$HOME/.local/share/nvim/lazy/plenary.nvim}"
    cache_dir="$(mktemp -d)"
    trap 'rm -rf "$cache_dir"' EXIT

    if [ ! -d "$plenary" ]; then
        printf 'FAIL: plenary.nvim not found at %s\n' "$plenary" >&2
        exit 1
    fi

    XDG_CONFIG_HOME="$PWD/home/.config" XDG_CACHE_HOME="$cache_dir" nvim --headless -u NONE \
        --cmd "set runtimepath^=$plenary" \
        -c "lua require('plenary.test_harness').test_directory('$plugin_root/tests/plenary', { minimal_init = '$plugin_root/tests/minimal_init.lua', sequential = true })"

hooks-install:
    git-hooks install

hooks-status:
    git-hooks status

nix-darwin-sandbox-readme:
    cat sandbox/nix-darwin-macos/README.md

nix-darwin-sandbox-check:
    #!/usr/bin/env bash
    set -euo pipefail

    sandbox="$PWD/sandbox/nix-darwin-macos"
    host="$(scutil --get LocalHostName 2>/dev/null || echo "unknown-host")"

    printf 'sandbox: %s\n' "$sandbox"
    printf 'local-hostname: %s\n' "$host"

    if ! command -v nix >/dev/null 2>&1; then
        printf 'nix: not installed\n'
        printf 'next: install nix, then run `nix flake show ./sandbox/nix-darwin-macos`\n'
        exit 0
    fi

    nix --extra-experimental-features "nix-command flakes" flake show "$sandbox"

    if [ "$host" != "Jasons-MacBook-Pro-M5" ]; then
        printf 'note: flake output is keyed to Jasons-MacBook-Pro-M5; rename sandbox host before switch if needed\n'
    fi

[private]
sync:
    #!/usr/bin/env bash
    set -euo pipefail
    printf 'Use `git pull --rebase` and then `just up`.\n' >&2
    exit 1

[private]
fn-wispr-qa:
    #!/usr/bin/env bash
    set -euo pipefail

    fail=0

    pass() {
        printf "PASS: %s\n" "$1"
    }

    warn() {
        printf "WARN: %s\n" "$1"
    }

    bad() {
        printf "FAIL: %s\n" "$1"
        fail=1
    }

    fn_state=$(defaults read -g com.apple.keyboard.fnState 2>/dev/null || true)
    if [ "$fn_state" = "1" ]; then
        pass "macOS uses F1..F12 as standard function keys (fnState=1)"
    else
        bad "macOS fnState expected 1, got '${fn_state:-unset}'"
    fi

    fn_usage=$(defaults read com.apple.HIToolbox AppleFnUsageType 2>/dev/null || true)
    if [ "$fn_usage" = "0" ]; then
        pass "Fn/Globe key press does nothing; Fn is a pure modifier (AppleFnUsageType=0)"
    else
        bad "AppleFnUsageType expected 0, got '${fn_usage:-unset}'"
    fi

    wispr_cfg="$HOME/Library/Application Support/Wispr Flow/config.json"
    if [ ! -f "$wispr_cfg" ]; then
        bad "Wispr Flow config not found at $wispr_cfg"
    elif ! command -v jq >/dev/null 2>&1; then
        bad "jq not found; cannot validate Wispr config"
    else
        popo_user=$(jq -r '.prefs.user.shortcuts // {} | to_entries[]? | select(.value=="popo") | .key' "$wispr_cfg" | head -n 1)
        popo_cache=$(jq -r '.prefs.cache.splitKeybinds // [] | map(select(.value=="popo") | .shortcut[0]) | .[0] // empty' "$wispr_cfg")
        ptt_user=$(jq -r '.prefs.user.shortcuts // {} | to_entries[]? | select(.value=="ptt") | .key' "$wispr_cfg" | head -n 1)
        ptt_cache=$(jq -r '.prefs.cache.splitKeybinds // [] | map(select(.value=="ptt") | .shortcut[0]) | .[0] // empty' "$wispr_cfg")
        if [ "$popo_user" = "100" ] && [ "$popo_cache" = "100" ] && [ "$ptt_user" = "101" ] && [ "$ptt_cache" = "101" ]; then
            pass "Wispr Flow shortcuts are F8=toggle(popo) and F9=press/hold(ptt) in user+cache configs"
        else
            bad "Wispr Flow expected F8=popo(100) and F9=ptt(101), got popo user='${popo_user:-unset}' cache='${popo_cache:-unset}' ptt user='${ptt_user:-unset}' cache='${ptt_cache:-unset}'"
        fi

        acc_perm=$(jq -r '.prefs.permissions[]? | select(.name=="accessibility") | .granted' "$wispr_cfg" | head -n 1)
        mic_perm=$(jq -r '.prefs.permissions[]? | select(.name=="microphone") | .granted' "$wispr_cfg" | head -n 1)
        if [ "$acc_perm" = "true" ]; then
            pass "Wispr accessibility permission is granted (config state)"
        else
            bad "Wispr accessibility permission is not granted (config state)"
        fi
        if [ "$mic_perm" = "true" ]; then
            pass "Wispr microphone permission is granted (config state)"
        else
            bad "Wispr microphone permission is not granted (config state)"
        fi
    fi

    if pgrep -f "Wispr Flow\\.app/Contents/MacOS/Wispr Flow" >/dev/null; then
        pass "Wispr Flow process is running"
    else
        warn "Wispr Flow process is not running (hotkey cannot be exercised live)"
    fi

    if [ "$fail" -ne 0 ]; then
        printf "\nResult: FAIL\n"
        exit 1
    fi

    printf "\nResult: PASS\n"

agentsview-install:
    DOTFILES_ROOT={{ justfile_directory() }} bash scripts/setup/after/19-agentsview.sh

gh-extensions-sync:
    DOTFILES_ROOT={{ justfile_directory() }} bash scripts/setup/after/21-gh-extensions.sh

agentsview-version:
    #!/usr/bin/env bash
    set -euo pipefail

    printf 'Pinned: %s\n' "$(tr -d '[:space:]' < scripts/data/agentsview-version.txt)"
    if [ -x "$HOME/.local/share/agentsview/bin/agentsview" ]; then
        "$HOME/.local/share/agentsview/bin/agentsview" version
    else
        printf 'Installed: not installed\n'
    fi

[private]
brew:
    brew bundle --file=scripts/data/Brewfile

[private]
brew-check:
    brew bundle check --file=scripts/data/Brewfile --verbose || true

[private]
brew-cleanup:
    brew bundle cleanup --file=scripts/data/Brewfile

[private]
shan *args:
    shan {{ args }}

[private]
transcript-dump *args:
    shan transcript dump {{ args }}

[private]
transcript-analyze *args:
    shan transcript analyze {{ args }}

[private]
task-dump *args:
    shan task dump {{ args }}

[private]
task-open *args:
    shan task open {{ args }}

browser-probe := "research/browser-native-host-prototype/host/agent-browser-host.ts"

browser-probe-serve:
    bun {{ browser-probe }} serve

browser-probe-status:
    bun {{ browser-probe }} status

browser-probe-snapshot:
    bun {{ browser-probe }} snapshot

browser-probe-locate selector:
    bun {{ browser-probe }} locate "{{ selector }}"

browser-probe-navigate url:
    bun {{ browser-probe }} navigate "{{ url }}"

browser-probe-click selector:
    bun {{ browser-probe }} click "{{ selector }}"

browser-probe-fill selector text:
    bun {{ browser-probe }} fill "{{ selector }}" "{{ text }}"

browser-probe-native-click selector:
    bun {{ browser-probe }} native-click "{{ selector }}"

browser-probe-native-type text:
    bun {{ browser-probe }} native-type "{{ text }}"

# Install the user-level TypeSafe command and restore its maintained skill sections.
typesafe-install:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{ justfile_directory() }}/tools/typesafe"
    vp install --frozen-lockfile --ignore-scripts
    typesafe_source="{{ justfile_directory() }}/home/.local/bin/typesafe"
    typesafe_target="$HOME/.local/bin/typesafe"
    mkdir -p "$HOME/.local/bin"
    if [ ! -e "$typesafe_target" ] && [ ! -L "$typesafe_target" ]; then
        ln -s "$typesafe_source" "$typesafe_target"
    elif [ ! "$typesafe_target" -ef "$typesafe_source" ]; then
        printf 'Existing typesafe command is not this installation: %s\n' "$typesafe_target" >&2
        exit 1
    fi
    "$typesafe_target" install-skills

typesafe-types:
    cd tools/typesafe && vpr check:types

typesafe-test:
    cd tools/typesafe && vpr test
