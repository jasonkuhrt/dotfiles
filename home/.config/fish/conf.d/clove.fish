# clove shell integration (https://clove.fast)
if command -q clove
    # clove shell integration
    # Inside a clone, load the environment clove wrote next to its worktree
    # (only files carrying this token), and put things back on the way out.
    function __clove_env --on-variable PWD
        set -l d $PWD
        set -l f
        while true
            if test -f "$d/.clove-env"
                set f "$d/.clove-env"
                break
            end
            test "$d" = /; and break
            set d (string replace -r '/[^/]*$' '' -- $d)
            test -z "$d"; and set d /
        end
        if test -n "$f"; and test (head -n1 "$f") != "#clove-env 798cceda6b79d385d7719d0da2c0da43"
            set f
        end
        test "$f" = "$__clove_env_file"; and return
        for k in $__clove_env_keys
            set -l saved __clove_env_prev_$k
            if set -q $saved
                set -gx $k $$saved
                set -e $saved
            else
                set -e $k
            end
        end
        set -g __clove_env_keys
        set -g __clove_env_file $f
        test -z "$f"; and return
        for line in (cat "$f")
            string match -qr '^#' -- $line; and continue
            set -l k (string split -m1 = -- $line)[1]
            set -l v (string split -m1 = -- $line)[2]
            string match -qr '^[A-Za-z_][A-Za-z0-9_]*$' -- $k; or continue
            if set -q $k
                set -g __clove_env_prev_$k $$k
            end
            set -gx $k $v
            set -a __clove_env_keys $k
        end
    end
    __clove_env
    set -gx CLOVE_SHELL 2
    function clove
        set -l __clove_cd (mktemp (set -q TMPDIR; and echo $TMPDIR; or echo /tmp)/clove-cd.XXXXXX); or return
        CLOVE_CD_FILE=$__clove_cd command clove $argv
        set -l __clove_rc $status
        if test -s $__clove_cd
            builtin cd (cat $__clove_cd)
        end
        if test -s $__clove_cd.then
            command clove (cat $__clove_cd.then | string split ' '); or set __clove_rc $status
        end
        command rm -f $__clove_cd $__clove_cd.then
        return $__clove_rc
    end
    COMPLETE=fish command clove | source
end
