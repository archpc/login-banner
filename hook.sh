# shellcheck shell=sh
# Shows the login banner once per session. install.sh sources this from
# ~/.zshrc or ~/.shrc.
#
# It runs in an interactive shell on a terminal, outside tmux, agents and CI.
# zsh must also be a login shell. FreeBSD sh does not report that, so there
# LOGIN_BANNER_SHOWN alone limits the banner to the first shell.
case $- in
    *i*)
        # [[ ]] is reached only in zsh.
        # shellcheck disable=SC3010,SC3062
        if { [ -z "${ZSH_VERSION:-}" ] || [[ -o login ]]; } &&
            [ -t 0 ] && [ -t 1 ] &&
            [ -z "${LOGIN_BANNER_SHOWN:-}${TMUX:-}${AI_AGENT:-}${CI:-}" ]
        then
            export LOGIN_BANNER_SHOWN=1
            # dash starts faster than macOS /bin/sh; FreeBSD has only sh.
            # Passing on the width this shell already knows saves running stty.
            if [ -x /bin/dash ]; then
                COLUMNS=${COLUMNS:-} /bin/dash "$HOME/.local/share/login-banner/login-banner" || :
            else
                COLUMNS=${COLUMNS:-} /bin/sh "$HOME/.local/share/login-banner/login-banner" || :
            fi
        fi
        ;;
esac
