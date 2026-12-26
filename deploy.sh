#!/bin/sh
# Test this checkout here, then on each host, and install it only where the
# tests pass. Hosts are anything ssh accepts. Only the software is sent;
# personal content in ~/.config/login-banner stays as it is on each machine.
#
# Usage: deploy.sh host...
set -eu

source_dir=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
[ $# -gt 0 ] || { echo "usage: $0 host..." >&2; exit 2; }

sh "$source_dir/test.sh"

# Runs under the remote login shell, so it must suit both zsh and sh.
# shellcheck disable=SC2016
remote='set -eu
stage=$(mktemp -d)
trap '\''rm -rf "$stage"'\'' EXIT
tar -C "$stage" -xf -
sh "$stage/test.sh"
sh "$stage/install.sh"
"$HOME/.local/share/login-banner/login-banner" >/dev/null
echo verified'

for host do
    echo "== $host"
    # macOS tar must not send Apple metadata to FreeBSD.
    # shellcheck disable=SC2029
    COPYFILE_DISABLE=1 tar -C "$source_dir" --no-mac-metadata --no-xattrs \
        -cf - login-banner hook.sh install.sh test.sh art.txt remarks.txt tips |
        ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" "$remote"
done
