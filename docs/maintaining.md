# Maintaining login-banner

The repository holds the software and built-in content. Personal content lives
on each machine, outside both the repository and the installation. Installed
copies are output: an upgrade replaces anything edited in them.

## Built-in content

1. Edit `art.txt`, `remarks.txt` or a file under `tips/`.
2. `./test.sh`
3. `./login-banner` to look at it, and `COLUMNS=40 ./login-banner` for a narrow
   terminal.
4. Commit, then `./install.sh` here and `./deploy.sh` for other machines.

Rules, checked by `test.sh`: plain ASCII; no trailing spaces or duplicate lines
in tips and remarks. Keep art under about 40 columns; it is hidden on terminals
narrower than the art plus one column.

A tip should name a command or action and say what it does. Check it on the OS
it is filed under. A new OS needs a `case` branch in `login-banner` and a
`tips/<uname -s>.txt` file, with the name in lower case.

Built-in content is public: nothing about particular people or machines.

## Personal content

Edit the files in `~/.config/login-banner/`; the next banner uses them. No
install step is needed. See the README for the three file names.

To copy your content to another machine, do it yourself, deliberately:

```sh
ssh host 'mkdir -p .config/login-banner'
scp ~/.config/login-banner/remarks.txt host:.config/login-banner/
```

This overwrites that machine's file. Nothing here synchronizes or backs up the
directory, so include it in whatever backs up your other dotfiles.

## Install and deploy

`./install.sh` installs or upgrades for the current user. `./deploy.sh host...`
does the same on other machines, sending the software only:

1. runs `test.sh` here;
2. streams the tree to a temporary directory on each host;
3. runs `test.sh` there, and installs only if it passes;
4. runs the installed banner once.

A host is anything `ssh` accepts. It must allow non-interactive key login. The
first failure stops the run, so later hosts are left as they were.

The installer picks the startup file from `$SHELL`: `~/.zshrc` for zsh (under
`$ZDOTDIR` if set), `~/.shrc` for `sh`. For any other shell it prints the line
to add. If the file already mentions `login-banner` without that exact line, it
installs the files, reports the conflict and exits non-zero. Remove the old
reference and run it again.

## Roll back

The previous release is kept and can install itself:

```sh
cd ~/.local/share/login-banner-releases
ls -l ../login-banner          # the current release
sh ./<other-release>/install.sh
```

For anything older, check out that commit and run `./install.sh`. Rollback
changes the software only; personal content stays as it is.

## Remove

```sh
~/.local/share/login-banner/install.sh --uninstall
```

This removes the hook line, the symlink and the releases. It keeps
`~/.config/login-banner`; delete that yourself if you want it gone.

## The banner did not appear

Run it directly first: `~/.local/share/login-banner/login-banner`. If that
works, one of the hook's conditions stopped it:

| Condition | Check |
|---|---|
| Already shown in this session or a parent | `echo $LOGIN_BANNER_SHOWN` |
| Inside `tmux` | `echo $TMUX` |
| Agent or CI environment | `echo $AI_AGENT $CI` |
| zsh, but not a login shell | `[[ -o login ]] && echo login` |
| Input or output is not a terminal | `[ -t 0 ] && [ -t 1 ] && echo tty` |
| Disabled | `echo $LOGIN_BANNER_DISABLE` |
| Hook missing | `grep login-banner ~/.zshrc ~/.shrc` |

`LOGIN_BANNER_SHOWN` is exported, so programs started from a shell that showed
the banner inherit it, which can include terminal applications launched from
that shell.

A missing line in the output means its source returned nothing; the script
omits empty rows. `sh -x ~/.local/share/login-banner/login-banner` shows each
step.
