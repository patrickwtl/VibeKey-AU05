#!/bin/sh
# Manage this user's AU05 watcher only. No root access or global launchd changes.
set -eu
umask 077
PATH=/usr/bin:/bin:/usr/sbin:/sbin
export PATH

label=local.vibekey.au05
domain="gui/$(id -u)"
job="$domain/$label"
support="${HOME:?}/Library/Application Support/VibeKey-AU05"
program="$support/VibeKeyAU05"
session="$support/$label.plist"
login="$HOME/Library/LaunchAgents/$label.plist"

fail() { echo "$*" >&2; exit 1; }
loaded() { details=$(launchctl print "$job" 2>/dev/null); }
field() { printf '%s\n' "$details" | sed -n "s/^[[:space:]]*$1 = //p" | head -n 1; }

status() {
    if [ -f "$login" ]; then echo '已配置登录自启。'; else echo '未配置登录自启。'; fi
    if loaded; then
        [ "$(field program)" = "$program" ] || fail '发现同名的其他任务。'
        echo "任务状态 $(field state)  PID $(field pid)"
    else
        echo '当前未加载。'
    fi
}

stop() {
    if loaded; then
        [ "$(field program)" = "$program" ] || fail '同名任务的程序不同，未做改动。'
        launchctl bootout "$job"
        for attempt in 1 2 3 4 5 6 7 8 9 10; do
            if ! loaded; then return 0; fi
            sleep 0.2
        done
        fail '任务尚未停止，未继续修改。'
    fi
}

# Refuse to overwrite unrelated files even if they have the same name.
check_files() {
    [ ! -L "$support" ] && [ ! -L "$program" ] || fail '安装目标不可为符号链接。'
    for file in "$session" "$login"; do
        [ ! -L "$file" ] || fail '任务文件不可为符号链接。'
        [ -e "$file" ] || continue
        [ "$(plutil -extract Label raw "$file")" = "$label" ] &&
        [ "$(plutil -extract ProgramArguments.0 raw "$file")" = "$program" ] &&
        [ "$(plutil -extract ProgramArguments.1 raw "$file")" = watch ] ||
            fail '同名文件不属于 AU05，未做改动。'
    done
    if [ -e "$program" ] && [ ! -f "$session" ] && [ ! -f "$login" ]; then
        fail '安装目录中有未识别的同名程序，未做改动。'
    fi
}

start() {
    base="$(cd "$(dirname "$0")" && pwd -P)"
    case "$base" in
        */Contents/Resources) src="$base/../Helpers/VibeKeyAU05" ;;
        *) src="$base/.build/VibeKeyAU05" ;;
    esac
    [ -x "$src" ] || fail '请先构建 .build/VibeKeyAU05。'
    codesign --verify --strict "$src"
    check_files
    mkdir -p "$support" "$(dirname "$1")"
    stage=$(mktemp -d "$support/.stage.XXXXXXXX")
    trap 'rm -f "$stage/VibeKeyAU05" "$stage/job.plist"; rmdir "$stage"' EXIT
    cp "$src" "$stage/VibeKeyAU05"
    chmod 700 "$stage/VibeKeyAU05"
    plist="$stage/job.plist"
    plutil -create xml1 "$plist"
    plutil -insert Label -string "$label" "$plist"
    plutil -insert ProgramArguments -array "$plist"
    plutil -insert ProgramArguments.0 -string "$program" "$plist"
    plutil -insert ProgramArguments.1 -string watch "$plist"
    plutil -insert RunAtLoad -bool true "$plist"
    plutil -insert KeepAlive -bool true "$plist"
    plutil -insert ThrottleInterval -integer 10 "$plist"
    plutil -lint -s "$plist"
    stop
    mv -f "$plist" "$1"
    mv -f "$stage/VibeKeyAU05" "$program"
    rm -f "$2"
    launchctl bootstrap "$domain" "$1"
    sleep 1
    status
    loaded && [ "$(field state)" = running ] || fail '任务未正常运行，请检查当前用户的后台项目设置。'
}

case "${1:-}" in
    start) start "$session" "$login" ;;
    install) start "$login" "$session" ;;
    status) status ;;
    state)
        check_files
        state=stopped
        mode=manual
        [ ! -f "$login" ] || mode=login
        if loaded; then
            [ "$(field program)" = "$program" ] || fail '同名任务的程序不同。'
            state=waiting
            [ "$(field state)" != running ] || state=running
        fi
        printf '%s %s\n' "$state" "$mode" ;;
    stop) stop; status ;;
    uninstall)
        check_files
        stop
        rm -f "$session" "$login" "$program"
        rmdir "$support" 2>/dev/null || :
        status ;;
    *) fail '用法  ./service.sh start | install | status | stop | uninstall' ;;
esac
