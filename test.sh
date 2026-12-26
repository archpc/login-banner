#!/bin/sh
# Tests for login-banner, on macOS or FreeBSD with base-system tools only.
# sysctl, df and freebsd-version are stubbed, so both platforms' code paths are
# exercised on either one. Nothing outside a temporary directory is touched.
#
# Usage: test.sh
set -u
repo=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
unset COLUMNS LOGIN_BANNER_DISABLE XDG_CONFIG_HOME LOGIN_BANNER_SHOWN TMUX AI_AGENT CI ZDOTDIR
failures=0

fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}
equals() { [ "$2" = "$3" ] || { fail "$1"; printf -- '--- expected\n%s\n--- got\n%s\n' "$2" "$3"; }; }
contains() { case $2 in *"$3"*) ;; *) fail "$1" ;; esac; }
lacks() { case $2 in *"$3"*) fail "$1" ;; esac; }

# --- a copy of the banner with stubbed system tools --------------------------
data=$work/data
config=$work/config/login-banner
mkdir -p "$work/stub" "$data/tips" "$config"
sed -e "s|^PATH=/|PATH=$work/stub:/|" -e "s|^fortunes=.*|fortunes=$data/fortunes|" \
    "$repo/login-banner" > "$data/login-banner"

cat > "$work/stub/sysctl" <<'STUB'
#!/bin/sh
cat "$SYSCTL_FILE"
STUB
cat > "$work/stub/df" <<'STUB'
#!/bin/sh
echo "Filesystem 1024-blocks Used Available Capacity Mounted"
echo "/dev/disk3s1s1 971298980 13517876 ${DF_AVAIL:-300481904} 5% /"
STUB
cat > "$work/stub/freebsd-version" <<'STUB'
#!/bin/sh
echo "$USERLAND"
STUB
chmod +x "$work"/stub/*

# Booted 1 day, 1 minute and a few seconds ago: the zero hours must not show.
boot=$(($(date +%s) - 86465))
cat > "$work/darwin" <<EOF2
kern.ostype: Darwin
kern.osrelease: 27.3.0
kern.hostname: Mac.example
hw.machine: arm64
machdep.cpu.brand_string: Example CPU
hw.memsize: 17179869184
kern.boottime: { sec = $boot, usec = 0 } Thu
kern.osproductversion: 27.3.1
kern.osversion: 26C91
EOF2
cat > "$work/freebsd" <<EOF2
kern.ostype: FreeBSD
kern.osrelease: 15.2-RELEASE
kern.hostname: bsd.example
hw.machine: amd64
hw.model: Example(R) Processor X-1000 CPU @ 1.00GHz
hw.realmem: 8589934592
kern.boottime: { sec = $boot, usec = 0 } Thu
EOF2

# One built-in tip and remark each, so output is predictable.
printf ' [art 12]\n' > "$data/art.txt"
printf '\nA remark, after a blank line.\n' > "$data/remarks.txt"
echo 'A short tip.' > "$data/tips/darwin.txt"
echo 'See https://docs.freebsd.org/en/books/handbook/ for more about this.' > "$data/tips/freebsd.txt"

# banner SYSCTL_FIXTURE [COLUMNS]
banner() {
    SYSCTL_FILE=$work/$1 COLUMNS=${2:-} USERLAND=${USERLAND:-15.2-RELEASE} \
        XDG_CONFIG_HOME=$work/config sh "$data/login-banner"
}

# --- output ------------------------------------------------------------------
equals "macOS layout, 80 columns when not a terminal" \
"Welcome to Mac.
 [art 12]

OS:        macOS 27.3.1 (26C91)
Kernel:    Darwin 27.3.0 (arm64)
CPU:       Example CPU
Memory:    16 GiB
Disk:      286.6 GiB free of 926.3 GiB (69% used)
Uptime:    1 day, 1 minute

Tip:       A short tip.
Remark:    A remark, after a blank line." "$(banner darwin)"

equals "FreeBSD layout, wrapping at 40 columns, long words whole" \
"Welcome to bsd.
 [art 12]

Kernel:    FreeBSD 15.2-RELEASE (amd64)
CPU:       Example(R) Processor X-1000
           CPU @ 1.00GHz
Memory:    8 GiB
Disk:      286.6 GiB free of 926.3 GiB
           (69% used)
Uptime:    1 day, 1 minute

Tip:       See
           https://docs.freebsd.org/en/books/handbook/
           for more about this.
Remark:    A remark, after a blank line." "$(banner freebsd 40)"

contains "patched userland is shown" "$(USERLAND=15.2-RELEASE-p1; banner freebsd)" \
    "OS:        FreeBSD 15.2-RELEASE-p1 userland"

lacks "no disk warning at 89% used" "$(export DF_AVAIL=106842888; banner darwin)" 'running low'
contains "disk warning at 90% used" "$(export DF_AVAIL=97129898; banner darwin)" \
    '(90% used, running low)'

for width in 1 20 21 33 60 200; do
    out=$(banner darwin "$width")
    case $out in
        *' '"
"*) fail "trailing space at width $width" ;;
    esac
    # A value line wider than the terminal may hold only one word.
    limit=$((width > 20 ? width : 20))
    wide=$(printf '%s\n' "$out" | awk -v limit="$limit" '
        length($0) > limit && NF > ($0 ~ /^[^ ]/ ? 2 : 1) && !/^Welcome/')
    [ -z "$wide" ] || fail "unwrapped text at width $width: $wide"
done

lacks "art hidden when too narrow" "$(banner darwin 9)" '[art'
contains "art shown when it fits" "$(banner darwin 10)" '[art'
for bad in abc 0 007 -5 99999999999999999999; do
    equals "COLUMNS=$bad means 80" "$(banner darwin 80)" "$(banner darwin "$bad" 2>&1)"
done
: > "$work/empty"
out=$(banner empty 2>&1)
contains "no system data" "$out" "Welcome to this machine."
lacks "no system data: no facts" "$out" "Kernel:"
printf '%s\n' "$out" | grep -q '^[A-Za-z ]*: *$' && fail "no system data: empty row"
equals "LOGIN_BANNER_DISABLE" "" "$(export LOGIN_BANNER_DISABLE=1; banner darwin)"

# --- personal content --------------------------------------------------------
# pairs: every distinct "tip remark" seen over many runs, on one line.
pairs() {
    runs=0
    while [ $runs -lt 120 ]; do
        banner darwin | awk '/^Tip:/ { t = $2 } /^Remark:/ { print t "-" $2 }'
        runs=$((runs + 1))
    done | sort -u | tr '\n' ' '
}
printf 't1\n' > "$data/tips/darwin.txt"
printf 'r1\nr2\n' > "$data/remarks.txt"
printf 't2\n' > "$config/tips.txt"
printf 'r2\nr3\n' > "$config/remarks.txt"
equals "personal lines add to built-in ones, and vary independently" \
    "t1-r1 t1-r2 t1-r3 t2-r1 t2-r2 t2-r3 " "$(pairs)"

printf 'fortune\nprose.\n\t\t-- Someone\n%%\nRun this:\n\n\tcommand\n%%\nlast\n' > "$data/fortunes"
printf '%%\n%0241d\n' 0 >> "$data/fortunes"
: > "$config/tips.txt"
printf 'r1\n' > "$data/remarks.txt"
: > "$config/remarks.txt"
runs=0
while [ $runs -lt 60 ]; do
    banner darwin | grep '^Tip:'
    runs=$((runs + 1))
done | sort -u > "$work/fortune-tips"
equals "fortune entries: prose joined, unsigned; examples and essays skipped" \
"Tip:       fortune prose.
Tip:       last
Tip:       t1" "$(cat "$work/fortune-tips")"
rm "$data/fortunes"

printf ' [mine]\n' > "$config/art.txt"
out=$(banner darwin)
contains "personal art is shown" "$out" '[mine]'
lacks "personal art replaces built-in art" "$out" '[art'
: > "$config/art.txt"
lacks "empty personal art turns art off" "$(banner darwin)" '['
printf ' [mine]\n' > "$config/art.txt"

mkdir -p "$work/xdg-home/.config"
cp -R "$config" "$work/xdg-home/.config/"
contains "HOME/.config is the default" \
    "$(SYSCTL_FILE=$work/darwin HOME=$work/xdg-home sh "$data/login-banner")" '[mine]'

# --- shipped data ------------------------------------------------------------
for file in "$repo/art.txt" "$repo/remarks.txt" "$repo"/tips/*.txt; do
    name=${file#"$repo"/}
    LC_ALL=C grep -q '[^ -~]' "$file" && fail "$name: not plain ASCII"
    [ "$name" != art.txt ] || continue
    grep -q ' $' "$file" && fail "$name: trailing space"
    [ -z "$(sort "$file" | uniq -d)" ] || fail "$name: duplicate lines"
done

# --- install, upgrade, uninstall ---------------------------------------------
home=$work/home
installed=$home/.local/share/login-banner
mkdir -p "$home"
printf 'keep=1' > "$home/.zshrc" # deliberately no final newline
mkdir -p "$home/.config/login-banner"
echo 'mine' > "$home/.config/login-banner/remarks.txt"
install() { HOME=$home SHELL=/bin/zsh sh "$repo/install.sh" "$@"; }

install > /dev/null || fail "first install"
[ -L "$installed" ] && [ -x "$installed/login-banner" ] || fail "installed layout"
equals "one hook line" 1 "$(grep -c '# login-banner$' "$home/.zshrc")"
first=$(readlink "$installed")
equals "reinstall changes nothing" "already up to date" "$(install)"
echo changed >> "$installed/tips/darwin.txt"
install > /dev/null || fail "upgrade"
[ "$(readlink "$installed")" != "$first" ] || fail "upgrade did not switch release"
[ -d "$first" ] || fail "previous release not kept"
HOME=$home SHELL=/bin/zsh sh "$first/install.sh" > /dev/null || fail "rollback"
equals "rollback restores the previous release" 1 \
    "$(grep -c '^changed$' "$installed/tips/darwin.txt")"
equals "upgrade and rollback keep personal content" mine \
    "$(cat "$home/.config/login-banner/remarks.txt")"

install --uninstall > /dev/null || fail "uninstall"
[ ! -e "$installed" ] && [ ! -e "$installed-releases" ] || fail "files left behind"
equals "uninstall keeps personal content" mine \
    "$(cat "$home/.config/login-banner/remarks.txt")"
equals "uninstall restores the startup file" "keep=1" "$(cat "$home/.zshrc")"

mkdir -p "$installed"
echo old > "$installed/marker"
install > /dev/null || fail "install over a plain directory"
equals "plain directory kept" old "$(cat "$installed.old/marker")"

echo '. ~/something/login-banner' > "$home/.zshrc"
install > /dev/null 2>&1 && fail "foreign hook must be reported"
equals "foreign startup file untouched" '. ~/something/login-banner' "$(cat "$home/.zshrc")"

# --- shell hook --------------------------------------------------------------
# script(1) supplies the terminal the hook requires.
echo ". '$installed/hook.sh'" > "$work/session"
# hook [NAME=value]
hook() {
    env HOME="$home" "$@" script -q /dev/null sh -i "$work/session" \
        < /dev/null 2>&1 | grep -c 'Welcome to'
}
equals "hook on a terminal" 1 "$(hook)"
for setting in LOGIN_BANNER_SHOWN=1 TMUX=x AI_AGENT=x CI=1 LOGIN_BANNER_DISABLE=1; do
    equals "hook with $setting" 0 "$(hook "$setting")"
done
if command -v zsh > /dev/null; then
    zhook() {
        env HOME="$home" script -q /dev/null zsh -f "$@" "$work/session" \
            < /dev/null 2>&1 | grep -c 'Welcome to'
    }
    equals "zsh login shell" 1 "$(zhook -i -l)"
    equals "zsh non-login shell" 0 "$(zhook -i)"
fi
equals "hook without a terminal" "" \
    "$(HOME=$home sh -i -c ". '$installed/hook.sh'" < /dev/null 2>/dev/null)"

if [ $failures -eq 0 ]; then
    echo "all tests passed"
else
    echo "$failures failed"
    exit 1
fi
