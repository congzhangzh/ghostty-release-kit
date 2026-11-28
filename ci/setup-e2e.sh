#!/usr/bin/env bash
# ci/setup-e2e.sh <ghostty.exe> <out> (lane A's setup-e2e.v1, 2026-11-28): `ghostty +setup` / `+doctor` / `+setup --remove` on REAL Windows (Git Bash on
# a CI runner, the release's own package: share\ beside the exe). What Wine cannot show: the Start menu shortcut keeps
# its AppUserModelID (toasts), real HKCU keys, the real Windows build.
#   1. +doctor before: no ❌ that +setup would cure; the Start menu and Explorer lines are ⚠️ (or the installer's, then skipped)
#   2. +setup --yes: exit 0; Ghostty.lnk in %APPDATA%\...\Programs; the three GhosttyHere keys with GhosttySetup = this exe
#   3. +doctor: "✅ Start menu: ... toasts on" (the AppUserModelID kept) and "✅ Explorer"
#   4. +setup --remove --yes: exit 0; the shortcut and the three keys are gone
#   5. +doctor: "⚠️ Start menu: no Ghostty shortcut" again
# Prints one line per check, then PASS or FAIL (n); the doctor outputs are kept in <out>.
set -u
exe=$1 out=$2; mkdir -p "$out"
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'
fails=0
fact() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (got '$2', want '$3')"; fails=$((fails+1)); fi; }
run() { name=$1; shift; "$exe" "$@" < /dev/null > "$out/$name.txt" 2> "$out/$name.err"; echo $? > "$out/$name.rc"; tr -d '\r' < "$out/$name.txt" > "$out/$name.u.txt"; }
has() { grep -c -- "$2" "$out/$1.u.txt"; }
lnk="$APPDATA/Microsoft/Windows/Start Menu/Programs/Ghostty.lnk"
key() { echo "HKCU\\Software\\Classes\\$1\\shell\\GhosttyHere"; }
ours() { reg query "$(key "$1")" /v GhosttySetup > /dev/null 2>&1 && echo ours || { reg query "$(key "$1")" > /dev/null 2>&1 && echo other || echo none; }; }

run doctor1 +doctor
sed "s/^/#    /" "$out/doctor1.u.txt"
if [ -e "$lnk" ] && [ "$(has doctor1 '+setup.s)')" = 0 ]; then
  echo "#    an installer's Ghostty is here (its shortcut exists): +setup must leave it alone, the rest is skipped"
  run setup-other +setup --yes
  fact "the installer's shortcut is left alone" "$(has setup-other 'not written by +setup .*left alone')" 1
  [ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"; exit $fails
fi
fact "1. before: the Start menu line warns" "$(has doctor1 '⚠️ Start menu: no Ghostty shortcut')" 1

run setup +setup --yes
fact "2. +setup --yes: exit 0" "$(cat "$out/setup.rc")" 0
fact "2. the shortcut is there" "$([ -e "$lnk" ] && echo yes || echo no)" yes
fact "2. the keys are +setup's" "$(ours Directory)/$(ours 'Directory\Background')/$(ours Drive)" ours/ours/ours

run doctor2 +doctor
sed 's/^/#    /' "$out/doctor2.u.txt"
fact "3. Start menu ✅ with the AppUserModelID (toasts on)" "$(has doctor2 '✅ Start menu: .*toasts on')" 1
fact "3. Explorer ✅" "$(has doctor2 '✅ Explorer:')" 1

run remove +setup --remove --yes
fact "4. --remove: exit 0" "$(cat "$out/remove.rc")" 0
fact "4. the shortcut is gone" "$([ -e "$lnk" ] && echo yes || echo no)" no
fact "4. the keys are gone" "$(ours Directory)/$(ours 'Directory\Background')/$(ours Drive)" none/none/none

run doctor3 +doctor
fact "5. after: the Start menu line warns again" "$(has doctor3 '⚠️ Start menu: no Ghostty shortcut')" 1
[ $fails = 0 ] && echo PASS || echo "FAIL ($fails)"
exit $fails
