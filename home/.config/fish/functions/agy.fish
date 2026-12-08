function agy --description 'Antigravity on the account agy-default names'
    if test "$SSH_TTY" = codexbar-scoped
        AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1 command agy $argv
        return
    end
    if test "$argv[1]" = acp; or test -n "$AGY_ACP_FORCE_FILE_STORAGE$GEMINI_HOME$ANTIGRAVITY_GEMINI_DIR$ANTIGRAVITY_APP_DATA_DIR"
        command agy $argv
        return
    end
    for arg in $argv
        switch "$arg"
            case --gemini-dir '--gemini-dir=*' --gemini_dir '--gemini_dir=*' --app-data-dir '--app-data-dir=*' --app_data_dir '--app_data_dir=*'
                command agy $argv
                return
        end
    end
    agy-account (agy-default) $argv
end
