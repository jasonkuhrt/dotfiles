#!/bin/sh
set -eu

case "${1:-}" in
    where)
        printf '%s\n' "${CODEX_HOME:-}"
        ;;
    args)
        shift
        printf '<%s>\n' "$@"
        ;;
    exit)
        exit "$2"
        ;;
    *)
        exit 2
        ;;
esac
