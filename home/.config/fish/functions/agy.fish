function agy --description 'Antigravity on the account agy-default names'
    if test "$SSH_TTY" = codexbar-scoped
        AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 command agy $argv
        return
    end
    agy-account (agy-default) $argv
end
