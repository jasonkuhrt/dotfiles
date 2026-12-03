function agy-default --description 'Show or set the account plain agy runs'
    if not set -q argv[1]
        set -q agy_default_account; or set -l agy_default_account 1
        echo $agy_default_account
        return
    end

    if set -q argv[2]; or not string match -qr '^([1-9]|auto)$' -- "$argv[1]"
        echo 'usage: agy-default [1-9|auto]' >&2
        return 2
    end

    set -U agy_default_account $argv[1]
end
