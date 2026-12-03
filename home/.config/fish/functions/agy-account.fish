# The CLI and T3 storage contract is documented in docs/antigravity-account.md.
function agy-account --description 'Run Antigravity as account N, sharing its file login with T3 Code'
    set -l account "$argv[1]"
    if not string match -qr '^([1-9]|auto)$' -- "$account"
        echo 'usage: agy-account <1-9|auto> [agy args...]' >&2
        return 2
    end

    set -l user_home $HOME
    set -q AGY_ACCOUNT_HOME[1]; and set user_home $AGY_ACCOUNT_HOME
    set -l bin /opt/homebrew/bin/agy
    set -q AGY_ACCOUNT_BIN[1]; and set bin $AGY_ACCOUNT_BIN

    if test "$account" = auto
        set account (__agy_auto_account "$user_home")
    end

    set -l profile (__agy_t3_profile "$user_home" "$account"); or return
    set -l account_home "$user_home/.agy-$account"
    set -l gemini "$account_home/.gemini"
    mkdir -p -m 700 "$profile" "$account_home" "$gemini/config"; or return

    # Link the directory so either program can replace the token file by renaming into it.
    set -l app_data "$gemini/antigravity-cli"
    __agy_link "$profile" "$app_data"; or return

    for name in AGENTS.md GEMINI.md config/skills config/skills.json
        set -l source "$user_home/.gemini/$name"
        set -l destination "$gemini/$name"
        test -e "$source"; or continue
        test -e "$destination"; and not test -L "$destination"; and continue
        __agy_link "$source" "$destination"; or return
    end

    __agy_run "$account_home" "$user_home" "$bin" $argv[2..]
end

function __agy_t3_profile --argument-names user_home account
    set -l instance antigravity
    test "$account" = 1; or set instance antigravity$account
    set -l digest (printf '%s' "$instance" | shasum -a 256 | string split -m 1 ' ')[1]
    test -n "$digest"; or return 1
    printf '%s\n' "$user_home/.t3/userdata/providers/antigravity/$digest/antigravity-acp"
end

function __agy_link --argument-names source destination
    if test -L "$destination"; and test (readlink "$destination") = "$source"
        return 0
    end
    if not test -e "$destination"; and not test -L "$destination"
        ln -sh "$source" "$destination" 2>/dev/null
        if test -L "$destination"; and test (readlink "$destination") = "$source"
            return 0
        end
    end
    echo "agy-account: cannot link $destination to $source; check the existing path and its permissions" >&2
    return 1
end

function __agy_run --argument-names account_home user_home bin
    env -u GEMINI_HOME -u ANTIGRAVITY_GEMINI_DIR -u ANTIGRAVITY_APP_DATA_DIR \
        -u GEMINI_API_KEY -u GOOGLE_API_KEY -u GOOGLE_APPLICATION_CREDENTIALS \
        -u GOOGLE_GENAI_USE_VERTEXAI \
        HOME="$account_home" AGY_ACCOUNT_HOME="$user_home" AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 \
        "$bin" $argv[4..]
end

function __agy_auto_account --argument-names user_home
    set -l fallback
    set -l candidates
    for account in (seq 1 9)
        set -l profile (__agy_t3_profile "$user_home" "$account"); or continue
        test -s "$profile/antigravity-oauth-token"; or continue
        set -q fallback[1]; or set fallback "$account"

        set -l usage (agy-account "$account" usage --json </dev/null 2>/dev/null)
        or continue
        # Each model group has its own quota. Its five-hour window can make that
        # group's weekly balance unusable, and an untouched week has an epoch reset.
        set -a candidates (printf '%s\n' $usage | jq -c --argjson account "$account" '
            select(.status == "SUCCESS" and .command.name == "usage")
            | .command.data.groups[]?
            | [.buckets[]? | select(.remaining_fraction | type == "number")] as $buckets
            | ($buckets | map(select(.window == "5h")) | all(.remaining_fraction > 0)) as $short_available
            | $buckets[]
            | select(.window == "weekly")
            | {
                account: $account,
                exhausted: (.remaining_fraction <= 0 or ($short_available | not)),
                reset: (try (.reset_time | sub("[.][0-9]+Z$"; "Z") | fromdateiso8601 | if . > 0 then . else null end) catch null)
              }
        ' 2>/dev/null)
    end

    set -l pick (printf '%s\n' $candidates | jq -sr '
        sort_by([.exhausted, (.reset == null), .reset, .account]) | first.account // empty
    ' 2>/dev/null)
    if test -n "$pick"
        isatty stderr; and echo "agy: account $pick selected by quota" >&2
        echo "$pick"
    else
        set -q fallback[1]; or set fallback 1
        isatty stderr; and echo "agy: no weekly usage figures, so account $fallback" >&2
        echo "$fallback"
    end
end
