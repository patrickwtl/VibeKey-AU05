#!/bin/sh
# Run on macOS. Both the launchd job and the executable are fixtures.
set -eu
umask 077
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH
root=$(cd "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d /private/tmp/vibekey-test.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
HOME="$work/测试 用户 & 1"
export HOME
resources="$work/Vibe Key.app/Contents/Resources"
mkdir -p "$HOME" "$resources" "$resources/../Helpers"
cd "$work"
service="$resources/service.sh"
src="$resources/../Helpers/VibeKeyAU05"
printf 'mock executable\n' > "$src"
chmod 700 "$src"

# service.sh resets PATH. Rewrite the command names in a disposable copy,
# including absolute invocations, so no test can fall back to system launchctl.
cat > "$service" <<'MOCK'
mock_signature() {
    [ "$1" = --verify ] && [ "$2" = --strict ] && [ -s "$3" ]
}
mock_job() {
    mock_state="$HOME/job"
    case "$1" in
        print)
            [ "$2" = "$job" ] && [ -f "$mock_state" ] && cat "$mock_state" ;;
        bootstrap)
            [ "$2" = "$domain" ] && [ ! -f "$mock_state" ] || return 1
            mock_program=$(plutil -extract ProgramArguments.0 raw "$3")
            [ -x "$mock_program" ] || return 1
            printf '  program = %s\n  state = running\n  pid = 1234\n' "$mock_program" > "$mock_state" ;;
        bootout)
            [ "$2" = "$job" ] && [ -f "$mock_state" ] || return 1
            rm "$mock_state" ;;
        *) return 1 ;;
    esac
}
MOCK
sed -e 's/launchctl/mock_job/g' -e 's/codesign/mock_signature/g' "$root/service.sh" >> "$service"
if grep -q launchctl "$service"; then exit 1; fi

run() {
    /usr/bin/env -i HOME="$HOME" PATH="$PATH" TMPDIR="$work" /bin/sh "$service" "$1" > "$work/output"
}
reject() {
    if run "$1" > "$work/error" 2>&1; then
        echo "unexpected success: $1" >&2
        exit 1
    fi
}
label=local.vibekey.au05
support="$HOME/Library/Application Support/VibeKey-AU05"
program="$support/VibeKeyAU05"
session="$support/$label.plist"
login="$HOME/Library/LaunchAgents/$label.plist"
running() {
    [ -f "$HOME/job" ] && [ -x "$program" ] || exit 1
    cmp "$src" "$program"
    [ "$(plutil -extract Label raw "$1")" = "$label" ]
    [ "$(plutil -extract ProgramArguments.0 raw "$1")" = "$program" ]
    [ "$(plutil -extract ProgramArguments.1 raw "$1")" = watch ]
    [ "$(plutil -extract RunAtLoad raw "$1")" = true ]
    run status
    grep -q 'running.*1234' "$work/output"
}

run install
running "$login"
run state
grep -qx 'running login' "$work/output"
[ ! -e "$session" ]
run stop
run state
grep -qx 'stopped login' "$work/output"
[ ! -e "$HOME/job" ]
[ -f "$login" ]
run start
running "$session"
run state
grep -qx 'running manual' "$work/output"
[ ! -e "$login" ]
run install
running "$login"
[ ! -e "$session" ]
run uninstall
run state
grep -qx 'stopped manual' "$work/output"
[ ! -e "$HOME/job" ]
[ ! -e "$login" ]
[ ! -e "$program" ]
echo 'ok - simulated install, stop, session, restart and uninstall'

# A foreign job can use the same label even without a plist on disk.
printf '  program = /other/program\n' > "$HOME/job"
reject stop
reject install
reject uninstall
[ "$(cat "$HOME/job")" = '  program = /other/program' ]
rm "$HOME/job"

# A foreign plist, unowned executable or symlink must survive intact.
plutil -create xml1 "$login"
plutil -insert Label -string "$label" "$login"
plutil -insert ProgramArguments -json '["/other/program","watch"]' "$login"
cp "$login" "$work/original"
reject start
reject uninstall
cmp "$login" "$work/original"
rm "$login"
mkdir -p "$support"
printf 'foreign' > "$program"
reject install
reject uninstall
[ "$(cat "$program")" = foreign ]
rm "$program"
ln -s "$work/original" "$session"
reject install
reject uninstall
[ -L "$session" ]
cmp "$session" "$work/original"
[ ! -e "$HOME/job" ]
echo 'ok - unrelated jobs, files and symlinks preserved'
