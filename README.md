# login-banner

A small FreeBSD-inspired login banner for macOS and FreeBSD: a few facts about
the machine, a tip, and a remark from the department. POSIX `sh` and base-system
tools only.

```
Welcome to example.
      ______________________
     |                      |
     |  $ _                 |
     ...
```

## Use

```sh
git clone https://github.com/archpc/login-banner.git
cd login-banner
./install.sh
```

| Task | Command |
|---|---|
| Install or upgrade | `./install.sh` |
| Remove | `~/.local/share/login-banner/install.sh --uninstall` |
| Install on other machines | `./deploy.sh host...` |
| Test | `./test.sh` |
| Preview | `./login-banner` or `COLUMNS=40 ./login-banner` |
| Silence | `export LOGIN_BANNER_DISABLE=1` |

The installer adds one line, ending `# login-banner`, to `~/.zshrc` or
`~/.shrc`. It does not edit a file that already mentions the banner.

The banner appears once, in an interactive shell on a terminal. It stays out of
`tmux` panes, nested shells, agent sessions (`AI_AGENT`), CI, `scp` and
`ssh host command`. In zsh the shell must also be a login shell.

On FreeBSD, tips also come from the system's `freebsd-tips` fortune file.

## Make it yours

Nothing needs configuring. To personalise a machine, put any of these plain
ASCII files in `~/.config/login-banner/` (`$XDG_CONFIG_HOME/login-banner/` if
that is set):

| File | Effect |
|---|---|
| `art.txt` | replaces the artwork; an empty file turns it off |
| `remarks.txt` | adds remarks, one per line |
| `tips.txt` | adds tips, one per line |

Installing, upgrading, deploying and uninstalling never touch this directory.

## More

- [Maintaining it](docs/maintaining.md): content, deploying, rolling back and
  troubleshooting.
- [How it works](docs/design.md): design decisions, measurements and limits.
