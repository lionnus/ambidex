#!/usr/bin/env bash
# Check the macOS command and the app's start against the real mouse setting, then put it back.
# COVERAGE=1 also prints the line coverage of the command.
set -euo pipefail
trap 'echo "FAIL line $LINENO" >&2' ERR
cd "$(dirname "$0")"

dir=$(mktemp -d)
domain=io.github.lionnus.ambidex
flags=()
[[ -z ${COVERAGE:-} ]] || flags=(-profile-generate -profile-coverage-mapping)
swiftc -suppress-warnings ${flags[@]+"${flags[@]}"} ambidex.swift -o "$dir/Ambidex-test"
ln -s Ambidex-test "$dir/ambidex"
export LLVM_PROFILE_FILE="$dir/%p.profraw"

ambidex() { "$dir/ambidex" "$@"; }
mode() { ioreg -l -w0 -r -c IOHIDSystem | grep -o '"HIDPointerButtonMode"=[0-9]' | head -n1 | cut -d= -f2; }

before=$(ambidex status)
saved=$(defaults read $domain hand 2>/dev/null || true)
app=
cleanup() {
  [[ -z $app ]] || kill "$app" 2>/dev/null || true
  ambidex "$before" >/dev/null
  if [[ -n $saved ]]; then defaults write $domain hand "$saved"; else defaults delete $domain hand; fi
  rm -rf "$dir"
}
trap cleanup EXIT

[[ $(ambidex right) == right && $(mode) == 2 ]]
[[ $(ambidex) == left && $(mode) == 1 ]]
[[ $(ambidex status) == left ]]
[[ $(ambidex toggle) == right && $(mode) == 2 ]]
[[ $(defaults read $domain hand) == right ]]
[[ $(ambidex --help) == Usage:* ]]
code=0; ambidex nonsense 2>/dev/null || code=$?; [[ $code == 2 ]]

# The same day count as the Linux script, in time zones that can be a day apart.
for tz in Pacific/Kiritimati Pacific/Pago_Pago; do
  day=$(( $(date -j -u -f '%F %T' "$(TZ=$tz date +%F) 00:00:00" +%s) / 86400 ))
  want=right; (( day % 2 == 0 )) || want=left
  [[ $(TZ=$tz ambidex daily) == "$want" ]]
done

# The app sets the saved hand when it starts.
ambidex right >/dev/null
defaults write $domain hand left
"$dir/Ambidex-test" & app=$!
disown
for _ in {1..50}; do [[ $(mode) == 1 ]] && break; sleep 0.1; done
[[ $(mode) == 1 ]]

if [[ -n ${COVERAGE:-} ]]; then
  xcrun llvm-profdata merge "$dir"/*.profraw -o "$dir/all.profdata" 2>/dev/null
  xcrun llvm-cov report "$dir/Ambidex-test" -instr-profile "$dir/all.profdata"
fi
echo ok
