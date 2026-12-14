function codex --description 'Codex on the account codex-default names, or on auto the account to finish next: soonest weekly reset with quota left'
    # Explicit CODEX_HOME (T3 Code shadowHomePath, CodexBar, or codexN) bypasses account selection.
    if test -n "$CODEX_HOME"
        set -l bin "$CODEX_ACCOUNT_BIN"
        test -n "$bin"; or set bin "$HOME/.local/bin/codex"
        "$bin" $argv
        return $status
    end

    set -l account (codex-default)
    test "$account" = auto; and set account (__codex_auto_account)
    codex-account $account $argv
end

# Use it or lose it: of the accounts with quota left, the one whose week resets soonest, so
# quota about to expire is spent first. Exhausted accounts sort after eligible ones, and ties go
# to the lower account number.
function __codex_auto_account
    set -l user_home "$CODEX_ACCOUNT_HOME"
    test -n "$user_home"; or set user_home "$HOME"

    set -l helper "$CODEX_ACCOUNT_HELPER"
    if test -z "$helper"
        if test -x "$user_home/.local/libexec/codex/codex-account-helper"
            set helper "$user_home/.local/libexec/codex/codex-account-helper"
        else
            set helper "$HOME/.local/libexec/codex/codex-account-helper"
        end
    end

    set -l raw ("$helper" pick-auto "$user_home" 2>/dev/null)
    set -l pick (string split -m 1 \t -- "$raw")
    if test -z "$pick[1]"
        isatty stderr; and echo 'codex: no usage figures, so account 1' >&2
        echo 1
        return
    end
    if test -n "$pick[2]"
        isatty stderr; and echo "codex: account $pick[1], $pick[2]" >&2
    else
        isatty stderr; and echo "codex: no usage figures, so account $pick[1]" >&2
    end
    echo "$pick[1]"
end
