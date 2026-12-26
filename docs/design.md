# Design

## What runs

```
~/.zshrc or ~/.shrc  ->  hook.sh        should this shell show a banner?
                             login-banner
                               sysctl   OS, kernel, host, CPU, memory, boot time
                               df       disk size and free space
                               awk      clock, random tip and remark
                               stty     terminal width, if COLUMNS is unset
                               freebsd-version   FreeBSD only
```

Everything else is shell built-ins.

## Decisions

**Shell, not C.** A C probe making the same system queries ran in about 2 ms on
Apple silicon, against roughly 8 to 11 ms for the script. That difference did not
justify compiling on every host or shipping binaries for two platforms.

**One `sysctl`, one `awk`.** Process launches were the cost. The first version
made 26, including three calls to `sw_vers` at about 5 ms each. Asking `sysctl`
for both platforms' names at once works because unknown names are skipped.

**Queries overlap.** `sysctl` writes into a pipe while the next stage runs `df`
and then `awk`, so the wait is for the slower query, not both. They do not share
an output stream, so their lines cannot interleave.

**The hook passes `COLUMNS`.** The calling shell usually knows the width, which
saves running `stty`.

**`dash` when present.** macOS `/bin/sh` is a stub that starts `bash`. `dash`
saved 3 to 4 ms. The script remains plain `sh`, which FreeBSD runs directly.

**Fixed `PATH`.** GNU or Homebrew versions of `df` and `awk` must not change the
output.

**Releases and a symlink.** Replacing files one at a time can mix versions.
Each install is a complete directory, activated by renaming one symlink over
another. The previous release is kept so that a banner already running can
finish reading it.

**The hook is separate.** Whether to show a banner depends on the calling shell
(interactive, login), which a child process cannot see.

**Software and personal content are separate.** The repository and the releases
hold only what suits anyone. Personal files sit in the XDG configuration
directory, one set per machine, so upgrades cannot overwrite them and
publishing the repository cannot leak them. They are three optional plain
files, not a configuration format.

**Personal lines add, personal art replaces.** More remarks make the rotation
richer; two pictures would not. A line present in both places is counted once.

**Tips by OS.** Tips describe an operating system. FreeBSD also ships its own
login tips. They are read in place, so they follow the installed release and
cost no extra process, only about 1 ms of parsing. Regexes are kept off that
parser's per-line path because FreeBSD `awk` runs them slowly.

**Random picks come from `awk`.** It is seeded with the time plus process ID.
The earlier `(time + pid) % count` used one index for both files, which tied
the remark to the tip when one count divided the other.

**Disk shows size and free space.** APFS volumes and ZFS datasets share free
space, so one volume's "used" figure misleads. "Used" here is size minus free.
At 90% used the line adds "running low".

**No links or live checks.** Text that never changes stops being read, and
anything that touches the network would cost the speed gained.

**No cache or daemon.** Nothing is slow enough to need one.

## Measurements

December 2026, median, banner alone, run with `sh`:

| System | Before optimizing | After |
|---|---|---|
| macOS, Apple silicon | about 60 to 70 ms | about 11 ms |
| FreeBSD, amd64 | about 17 ms | about 5 ms |

To compare a change, run old and new alternately, at least a few hundred times
each. Load and power state move these numbers more than most edits do.

## Limits

- A word wider than the column, such as a long path, is never broken.
- Under 30 columns the label column leaves little room for text.
- FreeBSD `sh` does not report whether it is a login shell, so a first
  non-login shell also shows the banner.
- The CPU line is omitted on FreeBSD for processors other than amd64.
- Text is measured in bytes, which is why content must be ASCII.
