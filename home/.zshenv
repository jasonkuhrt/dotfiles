# Prefer managed tools over older system or manual installations. ~/.local/shims comes
# first so plain `claude` picks the account (docs/claude-account.md).
typeset -U path
path=("$HOME/.local/shims" "$HOME/.local/bin" /opt/homebrew/bin /opt/homebrew/sbin $path)

# Vite+ bin (https://viteplus.dev)
. "$HOME/.vite-plus/env"

# Secrets: the local file fish loads (config.fish, "Secrets"). Agent shells are zsh and
# never run fish, so its `set -gx NAME value` lines are exported here too.
if [[ -r ~/.config/fish/config.secrets.fish ]]; then
  while read -r _set _flag _name _value; do
    [[ $_set == set && $_flag == -gx && -n $_name ]] && export "$_name=${${_value#[\"\']}%[\"\']}"
  done < ~/.config/fish/config.secrets.fish
  unset _set _flag _name _value
fi
