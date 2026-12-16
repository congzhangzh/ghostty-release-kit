#!/usr/bin/env bash
# ci/launchdir-e2e.sh <ghostty.exe> <out> (2026-12-16): the folder the first shell opens in, for each way of starting Ghostty
# without arguments. Real Windows (Git Bash on a runner) or Wine (WINEPREFIX set, inside xvfb-run). <ghostty.exe> has
# its share\ beside it (+setup writes App Paths). The shell's folder is read from the shell itself: `cd > file` typed
# through the test pipe into its default shell, cmd.
#   1. ghostty.exe started in a folder: that folder; a new tab too. SHELL is set (as Git Bash does): still cmd
#   2. by name, in a folder: from PATH (typed in a shell), then through App Paths, what Explorer's address bar does
#      (ShellExecute, folder given). A runner's session is elevated and Wine reads App Paths from HKLM only: where
#      +setup's own key (HKCU) starts nothing, a line says so and the same key is tried in HKLM
#   3. started in System32 (elevated, a notification): the user's folder
#   4. started in ghostty.exe's own folder (a double-click, a taskbar pin): the user's folder
#   5. an explicit working-directory wins: in the config, on the command line, and `home`
# Prints ok/FAIL lines, then PASS or FAIL (n); exits with the fail count.
set -u
exe=$1 out=$2; mkdir -p "$out"; out=$(cd "$out" && pwd)
export GHOSTTY_WHATSNEW=off GHOSTTY_TEST_CONTROL=1 GHOSTTY_LOG=stderr MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' SHELL=/usr/bin/bash
fails=0
fact() { if [ "${2,,}" = "${3,,}" ]; then echo "ok   $1"; else echo "FAIL $1 (got '$2', want '$3')"; fails=$((fails+1)); fi; }
if [ -n "${WINEPREFIX:-}" ]; then
  W=wine; C=$WINEPREFIX/drive_c; win() { winepath -w "$1" 2> /dev/null | tr -d '\r'; }
  stop() { wine taskkill /f /im ghostty.exe > /dev/null 2>&1; }
  cfg=$(wine cmd /c 'echo %LOCALAPPDATA%' 2> /dev/null | tr -d '\r\n'); cfg=$(winepath -u "$cfg")/ghostty
else
  W=; C=/c; win() { cygpath -w "$1"; }
  stop() { taskkill /F /T /IM ghostty.exe > /dev/null 2>&1; }
  cfg=$(cygpath -u "$LOCALAPPDATA")/ghostty
fi
T=$C/ghostty-launchdir; mkdir -p "$T/a folder" "$T/other" "$cfg"
chosen='C:\ghostty-launchdir\a folder' other='C:\ghostty-launchdir\other'
exe=$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe"); wexe=$(win "$exe"); wdir=${wexe%\\*}
run_cmd() { # <line>...: a .cmd file, so no shell's quoting is in the way
  { echo '@echo off'; printf '%s\n' "$@"; } | sed 's/$/\r/' > "$T/run.cmd"; timeout 20 $W cmd /c 'C:\ghostty-launchdir\run.cmd' < /dev/null; }
home=$(run_cmd 'echo %HOMEDRIVE%%HOMEPATH%' 2> /dev/null | tr -d '\r\n')
sys=$(run_cmd 'echo %SystemRoot%\System32' 2> /dev/null | tr -d '\r\n')
echo "#    exe $wexe; home $home; system $sys"
ctl() { timeout 10 $W "$wexe" --ctl "$1" 2> /dev/null | tr -d '\r'; }
folder() { # the folder of the focused tab's shell
  rm -f "$T/cwd.txt"; ctl '{"cmd":"text","text":"cd > C:\\ghostty-launchdir\\cwd.txt\r"}' > /dev/null
  for _ in $(seq 20); do [ -s "$T/cwd.txt" ] && break; sleep 0.5; done
  [ -s "$T/cwd.txt" ] && tr -d '\r\n' < "$T/cwd.txt"; }
at() { # <name> <folder> <what cmd's start starts>: one Ghostty in that folder, up and answering
  stop; sleep 1; run_cmd "start \"\" /D \"$2\" $3" > "$out/$1.start.txt" 2>&1
  up $1; }
up() { # <name> [seconds]: wait for a Ghostty that answers
  local end=$((SECONDS + ${2:-60})); while [ $SECONDS -lt $end ]; do
    sleep 1; ctl '{"cmd":"hello"}' | grep -q '"ok":true' && { sleep 3; return 0; }; done
  echo "#    $1: no Ghostty answered in ${2:-60} s"; return 1; }

at 1 "$chosen" "\"$wexe\"";                 fact "1. started in a folder: opens there" "$(folder)" "$chosen"
ctl '{"cmd":"action","action":"new_tab"}' > "$out/1.newtab.txt"; sleep 4
                                            fact "1. a new tab: the same folder" "$(folder)" "$chosen"
stop; sleep 1; timeout 120 $W "$wexe" +setup --yes < /dev/null > "$out/setup.txt" 2>&1
stop; sleep 1; run_cmd "set PATH=$wdir;%PATH%" "cd /d \"$chosen\"" 'start "" ghostty' > "$out/2a.start.txt" 2>&1; up 2a
                                            fact "2. by name in a shell (PATH): opens there" "$(folder)" "$chosen"
ap='Software\Microsoft\Windows\CurrentVersion\App Paths\ghostty.exe'
$W reg query "HKCU\\$ap" > "$out/apppaths.txt" 2>&1
fact "2. +setup wrote App Paths for this exe" "$(tr -d '\r' < "$out/apppaths.txt" | grep -ciF "REG_SZ    $wexe" | awk '{print ($1 > 0) ? "yes" : "no"}')" yes
stop; sleep 1; run_cmd "start \"\" /D \"$chosen\" ghostty" > "$out/2b.start.txt" 2>&1
if ! up 2b 20; then
  echo "#    2. the per-user App Paths key started nothing in this session: trying the same key in HKLM"
  $W reg copy "HKCU\\$ap" "HKLM\\$ap" /s /f >> "$out/apppaths.txt" 2>&1; hklm=1
  at 2c "$chosen" ghostty
fi
                                            fact "2. by name (App Paths, as the address bar does): opens there" "$(folder)" "$chosen"
[ -n "${hklm:-}" ] && $W reg delete "HKLM\\$ap" /f >> "$out/apppaths.txt" 2>&1
at 3 "$sys" "\"$wexe\"";                    fact "3. started in System32: the user's folder" "$(folder)" "$home"
at 4 "$wdir" "\"$wexe\"";                   fact "4. started in its own folder: the user's folder" "$(folder)" "$home"
at 5a "$chosen" "\"$wexe\" \"--working-directory=$other\""
                                            fact "5. --working-directory wins" "$(folder)" "$other"
[ -e "$cfg/config.ghostty" ] && cp "$cfg/config.ghostty" "$out/config.ghostty.before"
echo "working-directory = $other" > "$cfg/config.ghostty"
at 5b "$chosen" "\"$wexe\"";                fact "5. working-directory in the config wins" "$(folder)" "$other"
echo "working-directory = home" > "$cfg/config.ghostty"
at 5c "$chosen" "\"$wexe\"";                fact "5. working-directory = home wins" "$(folder)" "$home"
stop; rm -f "$cfg/config.ghostty"; [ -e "$out/config.ghostty.before" ] && cp "$out/config.ghostty.before" "$cfg/config.ghostty"
 timeout 120 $W "$wexe" +setup --remove --yes < /dev/null > "$out/remove.txt" 2>&1
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
