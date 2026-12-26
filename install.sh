#!/bin/sh
# Install, upgrade or remove the banner for the current user.
#
# Usage: install.sh               install or upgrade from this directory
#        install.sh --uninstall   remove the banner and its shell hook
#
# Each version is copied to its own release directory, and one symlink is
# renamed over the last, so a login never sees a half-updated banner. The
# current and previous releases are kept. Personal content in
# ~/.config/login-banner is never read, written or removed.
set -eu
umask 022

dest=$HOME/.local/share/login-banner
releases=$HOME/.local/share/login-banner-releases
case ${SHELL:-} in
    */zsh) rc=${ZDOTDIR:-$HOME}/.zshrc ;;
    */sh) rc=$HOME/.shrc ;;
    *) rc='' ;;
esac
# shellcheck disable=SC2016
hook='[ ! -r "$HOME/.local/share/login-banner/hook.sh" ] || . "$HOME/.local/share/login-banner/hook.sh" # login-banner'

case ${1:-} in
    '') ;;
    --uninstall)
        if [ -n "$rc" ] && grep -qxF "$hook" "$rc" 2>/dev/null; then
            # Rewrite in place to keep the file's mode and any symlink.
            rest=$(grep -vxF "$hook" "$rc" || :)
            printf '%s\n' "$rest" > "$rc"
            echo "removed hook from $rc"
        fi
        [ ! -L "$dest" ] || rm "$dest"
        rm -rf "$releases"
        for left in "$dest" "$dest.old"; do
            [ ! -d "$left" ] || echo "left in place, remove by hand if unwanted: $left"
        done
        config=${XDG_CONFIG_HOME:-$HOME/.config}/login-banner
        [ ! -d "$config" ] || echo "kept your content: $config"
        echo "uninstalled"
        exit 0
        ;;
    *) echo "usage: $0 [--uninstall]" >&2; exit 2 ;;
esac

source_dir=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
release=$releases/$(date +%Y%m%d-%H%M%S)-$$
trap 'rm -rf "$release"' EXIT
mkdir -p "$release"
for item in login-banner hook.sh install.sh art.txt remarks.txt tips; do
    cp -R "$source_dir/$item" "$release/"
done
find "$release" -name .DS_Store -exec rm {} +
chmod 755 "$release/login-banner" "$release/install.sh"

if [ -L "$dest" ] && diff -r "$release" "$dest/" >/dev/null 2>&1; then
    echo "already up to date"
else
    previous=$(readlink "$dest" || :)
    # A plain directory is an install from before releases. Keep it.
    if [ -d "$dest" ] && [ ! -L "$dest" ]; then
        [ ! -e "$dest.old" ] || { echo "$dest.old is in the way" >&2; exit 1; }
        mv "$dest" "$dest.old"
        echo "kept the old installation in $dest.old"
    fi
    ln -s "$release" "$dest.new.$$"
    mv -fh "$dest.new.$$" "$dest"
    trap - EXIT
    for old in "$releases"/*; do
        [ "$old" = "$release" ] || [ "$old" = "$previous" ] || rm -rf "$old"
    done
    echo "installed $release"
fi

if [ -z "$rc" ]; then
    echo "unrecognised shell; add this to its startup file: $hook"
elif grep -qxF "$hook" "$rc" 2>/dev/null; then
    :
elif grep -q login-banner "$rc" 2>/dev/null; then
    echo "$rc already mentions login-banner; hook not added" >&2
    exit 1
else
    # The leading newline covers a file that does not end with one.
    [ ! -s "$rc" ] || [ -z "$(tail -c 1 "$rc")" ] || echo >> "$rc"
    printf '%s\n' "$hook" >> "$rc"
    echo "added hook to $rc"
fi
