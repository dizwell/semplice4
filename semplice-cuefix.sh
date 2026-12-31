#!/usr/bin/env bash
##########################################################################################################
# semplice-cuefix.sh: finds SuperFLACs whose embedded cuesheets have the wrong start times and repairs them.
#
# Versions of Semplice before 4.02 had a bug: if several SuperFLACs were created one after the other without
# quitting Semplice, the cuesheets of the second and all later ones were given the start times of the first.
# The music itself is not affected and plays perfectly, but an affected SuperFLAC would be cut in the wrong
# places if it were ever split back into separate tracks.
#
# Run it with the command: bash semplice-cuefix.sh
#
# It asks where your music is, checks every FLAC found there and tells you what it found. It then asks before
# repairing anything: until you say yes, nothing is changed.
#
# How it works: Semplice writes the length of every track on the first line of a cuesheet ("REM durations:").
# Each track should start at the total of the lengths before it, so the right start times can always be worked
# out. As a safeguard, a cuesheet is only repaired if those lengths also add up to the length of the SuperFLAC.
# Only the start times in the CUESHEET tag are changed: never the music, nor any other tag.
#
# It needs only metaflac (which Semplice needs too) and works on Linux, MacOS and Windows (WSL2).
#
# Copyright © Howard Rogers 2019-2027
# Version 1.00 - 27th December 2026
#
# This program is free software: you can redistribute it and/or modify it under the
# terms of the GNU General Public License as published by the Free Software Foundation,
# version 2.0 only of the License.
#
# This program is distributed in the hope that it will be useful, but WITHOUT ANY
# WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
# FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
#
# A copy of the GNU General Public License can be viewed at:
# https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html
##########################################################################################################
PROGVERSION="1.00"
REPORT="$HOME/semplice-cuefix-report.txt"
YELLOW=$'\033[93m' CYAN=$'\033[36m' RED=$'\033[91m' NORMAL=$'\033[0m'

WORK=$(mktemp -d "${TMPDIR:-/tmp}/cuefix.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'echo; echo; echo "Stopped: nothing has been changed."; exit 1' INT TERM HUP

function para { echo "$1" | fold -s -w 76 | sed 's/^/  /'; echo; }
function get_cue { metaflac --no-utf8-convert --show-tag=CUESHEET "$1" 2>/dev/null | sed '1s/^[^=]*=//'; }
function start_times { grep 'INDEX 01' "$1" | awk '{print $3}'; }
function progress { printf '\r  %s of %s FLACs %s ' "$1" "$2" "$3"; }

function ask_yn {
# Asks question $1 until y or n is pressed. True for y
local key
while true; do
  printf '  %s%s (y/n): %s' "$YELLOW" "$1" "$NORMAL"
  if ! read -r -s -n 1 key; then echo; return 1; fi
  case $key in [Yy]) echo "y"; echo; return 0;; [Nn]) echo "n"; echo; return 1;; *) printf '\r';; esac
done
}

function check_cue {
# Checks the cuesheet of FLAC $1, leaving the cuesheet as it is in $WORK/old and as it should be in $WORK/new.
# Returns: 0 = correct, 1 = wrong, 2 = no cuesheet, 3 = cuesheet not by Semplice, 4 = track lengths missing or don't add up
local samples=0 rate=0
get_cue "$1" > "$WORK/old"
if ! grep -q 'INDEX 01' "$WORK/old"; then return 2; fi
if ! head -n 1 "$WORK/old" | grep -q '^REM durations:'; then return 3; fi
{ read -r samples; read -r rate; } < <(metaflac --show-total-samples --show-sample-rate "$1" 2>/dev/null)

# Cuesheet times are mm:ss:ff, with 75 frames to the second. A start time is only wrong if it is out by more than
# a second: a frame or two either way is just rounding
LC_ALL=C awk -v samples="${samples:-0}" -v rate="${rate:-0}" -v out="$WORK/new" '
  function secs(x, a) { split(x, a, ":"); return a[1]*60 + a[2] + a[3]/75 }
  BEGIN { printf "" > out }
  NR==1 { for (i=3; i<=NF; i++) { d=$i; sub(/^#/, "", d); if (d !~ /^[0-9]+([.][0-9]+)?$/ || d+0==0) unknown=1; len[++n]=d+0; sum+=d } }
  /^[ \t]*INDEX 01 / {
    t++; whole=int(total+0.0000001); frames=int((total-whole)*75+0.00001); if (frames<0) frames=0
    right=sprintf("%02d:%02d:%02d", int(whole/60), whole%60, frames); if (t==1) right="00:00:00"
    diff=secs($3)-secs(right); if (diff<0) diff=-diff
    if (diff>1) { bad=1; sub(/INDEX 01 .*/, "INDEX 01 " right) }
    total+=len[t]
  }
  { print > out }
  END {
    if (rate==0 || n==0 || t!=n || unknown) exit 4
    gap=sum-samples/rate; if (gap<0) gap=-gap
    if (gap>1) exit 4
    exit bad+0
  }' "$WORK/old"
}

function repair_cue {
# Puts the corrected cuesheet ($WORK/new) into FLAC $1, then reads it back to make sure. The old cuesheet goes and the
# new one arrives in a single step, which Ctrl+C can't interrupt, so the file is never left without one
if [[ ! -w $1 ]]; then return 1; fi
( trap '' INT; metaflac --no-utf8-convert --remove-tag=CUESHEET --set-tag-from-file=CUESHEET="$WORK/new" "$1" >/dev/null 2>&1 )
get_cue "$1" > "$WORK/back"
[[ -s $WORK/back && $(cat "$WORK/back") == "$(cat "$WORK/new")" ]]
}

# ========================================================================================================
# Main code starts here
# ========================================================================================================
clear 2>/dev/null
echo; echo "  ${CYAN}Semplice Cuesheet Repair, version $PROGVERSION"
echo "  Copyright © Howard Rogers 2019-2027${NORMAL}"; echo
para "Versions of Semplice before 4.02 could give a SuperFLAC the wrong track start times in its embedded cuesheet, if it wasn't the first SuperFLAC to be created since Semplice was started."
para "Your music is not harmed and plays perfectly, but an affected SuperFLAC would be cut in the wrong places if you ever split it back into separate tracks."
para "This script finds any SuperFLACs with that problem and offers to repair them. It only looks to begin with: nothing is changed until you say so."

if ! command -v metaflac >/dev/null 2>&1; then
  para "${RED}The metaflac program was not found, so this script cannot continue. It comes with the 'flac' package of your operating system (or of Homebrew or MacPorts on a Mac): please install that and try again.${NORMAL}"
  exit 1
fi

# Where is the music? A folder dragged into the terminal window arrives with quotes or backslashes round its odd characters
while true; do
  echo "  ${YELLOW}Where is the root (that is, the topmost) folder of your music collection?${NORMAL}"
  echo "  Type its full name or drag the folder into this window, then press Enter."
  echo "  To cancel, just press Enter."; echo
  if ! IFS= read -r -e -p "  > " ROOT; then ROOT=""; fi
  echo
  ROOT="${ROOT#"${ROOT%%[![:space:]]*}"}"
  if [[ ! -d $ROOT ]]; then ROOT="${ROOT%"${ROOT##*[![:space:]]}"}"; fi
  if [[ -z $ROOT ]]; then echo "  Cancelled: nothing has been changed."; echo; exit 0; fi
  case $ROOT in \'*\'|\"*\") ROOT="${ROOT:1:${#ROOT}-2}";; esac
  case $ROOT in \~) ROOT="$HOME";; \~/*) ROOT="$HOME/${ROOT:2}";; esac
  if [[ ! -d $ROOT ]]; then
    UNESCAPED=$(printf '%s' "$ROOT" | sed 's/\\\(.\)/\1/g'); if [[ -d $UNESCAPED ]]; then ROOT="$UNESCAPED"; fi
  fi
  if [[ -d $ROOT && -r $ROOT ]]; then break; fi
  para "${RED}That folder does not exist or cannot be read: $ROOT${NORMAL}"
done
ROOT=$(cd "$ROOT" && pwd) || exit 1

# First pass: look, but change nothing
echo "  Looking for FLACs in $ROOT ..."
find "$ROOT" -type f -iname '*.flac' ! -name '._*' -print0 2>/dev/null > "$WORK/flacs"
TOTAL=$(($(tr -cd '\0' < "$WORK/flacs" | wc -c)))
if [[ $TOTAL -eq 0 ]]; then echo; para "There are no FLACs in that folder, nor in any folder within it."; exit 0; fi

if ! { echo "Semplice Cuesheet Repair, version $PROGVERSION: $(date '+%Y-%m-%d %H:%M:%S')"; echo "Music folder: $ROOT"; } 2>/dev/null > "$REPORT"; then REPORT="/dev/null"; fi
: > "$WORK/wrong"
SEEN=0 CORRECT=0 WRONG=0 NOCUE=0 FOREIGN=0 UNSURE=0
while IFS= read -r -d '' f <&3; do
  SEEN=$((SEEN+1)); if [[ $((SEEN % 20)) -eq 0 || $SEEN -eq $TOTAL ]]; then progress "$SEEN" "$TOTAL" "checked"; fi
  check_cue "$f"
  case $? in
    0 ) CORRECT=$((CORRECT+1));;
    1 ) WRONG=$((WRONG+1)); printf '%s\0' "$f" >> "$WORK/wrong"
        { echo; echo "WRONG: $f"
          paste -d' ' <(start_times "$WORK/old") <(start_times "$WORK/new") | awk '$1 != $2 { printf "   Track %02d: says %s, should be %s\n", NR, $1, $2 }'; } >> "$REPORT";;
    2 ) NOCUE=$((NOCUE+1));;
    3 ) FOREIGN=$((FOREIGN+1));;
    * ) UNSURE=$((UNSURE+1)); { echo; echo "CAN'T TELL (its track lengths are missing or don't add up to the length of the FLAC): $f"; } >> "$REPORT";;
  esac
done 3< "$WORK/flacs"
echo; echo

{ printf '  %-44s %s\n' "FLACs checked:" "$SEEN" "No cuesheet:" "$NOCUE" "Cuesheet not by Semplice (can't be judged):" "$FOREIGN" \
    "Cuesheet by Semplice and correct:" "$CORRECT" "Cuesheet by Semplice but WRONG:" "$WRONG" "Can't tell (will be left alone):" "$UNSURE"; } > "$WORK/totals"
cat "$WORK/totals"; { echo; cat "$WORK/totals"; } >> "$REPORT"
echo
if [[ $REPORT != "/dev/null" && $((WRONG+UNSURE)) -gt 0 ]]; then echo "  The full list is in $REPORT"; echo; fi

if [[ $WRONG -eq 0 ]]; then para "Good news: there is nothing to repair. Nothing has been changed."; exit 0; fi

# Second pass: repair, if they want it
para "Repairing a cuesheet changes only its start times: your music and all its other tags are left alone. Even so, it is always wise to have a backup of your music before letting any program loose on it."
if ! ask_yn "Do you want to repair the wrong cuesheets now?"; then
  echo "  Nothing has been changed. You can run this script again at any time."; echo; exit 0
fi

STOP=0; trap 'STOP=1' INT TERM HUP
DONE=0 FIXED=0 FAILED=0
while IFS= read -r -d '' f <&3; do
  if [[ $STOP -eq 1 ]]; then break; fi
  DONE=$((DONE+1)); progress "$DONE" "$WRONG" "repaired"
  check_cue "$f"
  if [[ $? -eq 1 ]] && repair_cue "$f"; then FIXED=$((FIXED+1)); else FAILED=$((FAILED+1)); { echo; echo "COULD NOT BE REPAIRED: $f"; } >> "$REPORT"; fi
done 3< "$WORK/wrong"
echo; echo
printf '  %-44s %s\n' "Repaired:" "$FIXED" "Could not be repaired:" "$FAILED" > "$WORK/totals"
cat "$WORK/totals"; { echo; cat "$WORK/totals"; } >> "$REPORT"
echo
if [[ $STOP -eq 1 ]]; then para "Stopped before all of them were done. Run this script again to repair the rest."; fi
if [[ $FAILED -gt 0 ]]; then para "${RED}Those that could not be repaired are listed at the end of $REPORT. The usual reason is not having permission to change the file.${NORMAL}"; fi
if [[ $STOP -eq 0 && $FAILED -eq 0 ]]; then para "All done!"; fi
