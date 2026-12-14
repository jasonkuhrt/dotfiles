function codex-default --description 'Show or set the account plain `codex` runs: codex-default [1-9|auto]'
    if not set -q argv[1]
        set -q codex_default_account; or set -l codex_default_account 1
        echo $codex_default_account
        return
    end

    if set -q argv[2]; or not string match -qr '^([1-9]|auto)$' -- "$argv[1]"
        echo 'usage: codex-default [1-9|auto]' >&2
        return 2
    end

    # Universal, so every open shell follows the flip at once.
    set -U codex_default_account $argv[1]
end
