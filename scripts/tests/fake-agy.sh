#!/bin/sh
set -eu

case "${1:-}" in
    --version)
        echo 1.6.1
        ;;
    where)
        printf '%s\n' "$HOME|${AGY_CLI_FORCE_FILE_TOKEN_STORAGE:-}|${SSH_TTY:-}"
        ;;
    acp)
        printf '%s\n' "$HOME|${GEMINI_HOME:-}|${ANTIGRAVITY_GEMINI_DIR:-}|${ANTIGRAVITY_APP_DATA_DIR:-}|$*"
        ;;
    args)
        shift
        printf '<%s>\n' "$@"
        ;;
    usage)
        test "${2:-}" = --json
        test "$AGY_CLI_FORCE_FILE_TOKEN_STORAGE" = 1
        token_dir="$HOME/.gemini/antigravity-cli"
        test -s "$token_dir/antigravity-oauth-token"
        cat "$token_dir/usage.json"
        ;;
    exit)
        exit "$2"
        ;;
    *)
        exit 2
        ;;
esac
