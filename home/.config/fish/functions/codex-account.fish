# Runs Codex as one of several accounts: own login in ~/.codex-N, setup and sessions shared with
# ~/.codex via the same shadow-home overlay T3 Code uses (docs/codex-account.md).
function codex-account --description 'Codex as account N: own login in ~/.codex-N, config and sessions shared with ~/.codex'
    set -l n $argv[1]
    if not string match -qr '^[1-9]$' -- "$n"
        echo 'usage: codex-account <1-9> [codex args...]' >&2
        return 2
    end

    set -l user_home "$CODEX_ACCOUNT_HOME"
    test -n "$user_home"; or set user_home "$HOME"

    set -l bin "$CODEX_ACCOUNT_BIN"
    test -n "$bin"; or set bin "$user_home/.local/bin/codex"

    set -l helper "$CODEX_ACCOUNT_HELPER"
    if test -z "$helper"
        if test -x "$user_home/.local/libexec/codex/codex-account-helper"
            set helper "$user_home/.local/libexec/codex/codex-account-helper"
        else
            set helper "$HOME/.local/libexec/codex/codex-account-helper"
        end
    end

    set -l base "$user_home/.codex"
    set -l dir "$user_home/.codex-$n"
    "$helper" prepare "$base" "$dir"; or return $status

    env CODEX_HOME="$dir" "$bin" $argv[2..]
end
