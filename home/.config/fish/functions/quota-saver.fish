function quota-saver --description "Show or set the Quota saver mode in the shared agent rules (on|off)"
    set -l repo ~/projects/jasonkuhrt/dotfiles
    set -l file home/.agents/AGENTS.md
    set -l current (string match -rg '^\*\*Quota saver: (on|off)\*\*' <$repo/$file)
    if test (count $argv) -eq 0
        echo "Quota saver: $current"
        return 0
    end
    if not contains -- $argv[1] on off
        echo "usage: quota-saver [on|off]" >&2
        return 2
    end
    if test "$current" = "$argv[1]"
        echo "Quota saver: already $current"
        return 0
    end
    sed -i '' -E "s/^\*\*Quota saver: (on|off)\*\*/**Quota saver: $argv[1]**/" $repo/$file
    and git -C $repo commit -q -m "rules: quota saver $argv[1]" -- $file
    and git -C $repo push -q
    and echo "Quota saver: $argv[1] (new sessions pick it up)"
end
