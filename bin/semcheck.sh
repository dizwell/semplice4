#!/usr/bin/env bash
####################################################################
#
# semcheck: routine for finding faulty SuperFLACs. Checks every
# FLAC in a folder, and in all the folders within it, against the
# track lengths that Semplice records on the first line of an
# embedded cuesheet ("REM durations:"). It only reports: no FLAC
# is ever changed.
#
####################################################################

function check_one_superflac {
# check_one_superflac FLAC: prints one word, then (after an ASCII unit separator) an explanation if there is one. The words are:
# good; none = no cuesheet; other = a cuesheet not made by Semplice; starts = wrong start times; lengths = the lengths don't add up.
# As in semplice-cuefix.sh, only differences of more than a second count: less than that is just rounding
metaflac --no-utf8-convert --show-total-samples --show-sample-rate --show-tag=CUESHEET "$1" 2>/dev/null | LC_ALL=C awk '
  function secs(x, a) { split(x, a, ":"); return a[1]*60 + a[2] + a[3]/75 }
  function hms(x) { x=int(x+0.5); return (x>=3600 ? sprintf("%d:%02d:%02d", int(x/3600), int(x/60)%60, x%60) : sprintf("%d:%02d", int(x/60), x%60)) }
  function verdict(word, why) { printf "%s\037%s\n", word, why; exit }
  { sub(/\r$/, "") }
  NR==1 { samples=$1+0; next }
  NR==2 { rate=$1+0; next }
  NR==3 {
    sub(/^[^=]*=/, "")
    if ($0 ~ /^REM durations:/) {
      ours=1; $0=$0
      for (i=3; i<=NF; i++) { d=$i; sub(/^#/, "", d); n++; if (d !~ /^[0-9]+([.][0-9]+)?$/ || d+0==0) unknown++; len[n]=d+0; sum+=d+0 }
    }
  }
  /^[ \t]*INDEX 01 / { t++; diff=secs($3)-total; if (diff<0) diff=-diff; if (diff>1) wrong++; total+=len[t] }
  END {
    if (t==0) verdict("none")
    if (!ours) verdict("other")
    if (rate==0 || samples==0) verdict("lengths", "It contains no music, or its length cannot be read")
    lasts=samples/rate; gap=sum-lasts; if (gap<0) gap=-gap
    if (unknown) verdict("lengths", "Lasts " hms(lasts) ", but the cuesheet does not know the length of every track")
    if (t!=n) verdict("lengths", "Lasts " hms(lasts) ", but the cuesheet has " t " track" (t==1 ? "" : "s") " and " n " track length" (n==1 ? "" : "s"))
    if (gap>1) verdict("lengths", "Lasts " hms(lasts) ", but its tracks add up to " hms(sum))
    if (wrong) verdict("starts", wrong " of its " t " tracks " (wrong==1 ? "has" : "have") " the wrong start time")
    verdict("good")
  }'
}

function show_check_progress {
# On-screen feedback while checking, just as Giocoso's database refresh does it: a percentage gauge, with the folder being
# checked flashing by beneath it, on line 25. The gauge is only redrawn when the percentage changes
NEWPERCENTAGE=$((SEEN*100/TOTAL))
if [[ $NEWPERCENTAGE -ne $PERCENTAGE ]]; then
  PERCENTAGE=$NEWPERCENTAGE; LASTFOLDER=""
  echo "$PERCENTAGE" | dialog --backtitle "Semplice SuperFLAC Integrity Testing" --title " Checking SuperFLACs " --gauge "\nChecking $TOTAL FLACs..." 10 70 0
fi
FOLDER="${f%/*}"
if [[ $FOLDER != "$LASTFOLDER" ]]; then
  LASTFOLDER="$FOLDER"; SHOWN="…${FOLDER#"${CHECKDIR%/}"}"
  if [[ ${#SHOWN} -gt 90 ]]; then SHOWN="${SHOWN:0:89}>"; fi               # Trimmed to fit, if longer
  tput civis; tput cup 25 1; printf '%95s' ""; tput cup 25 4; tput setaf $INFOTEXT; printf '%s' "$SHOWN"
fi
}

function check_superflacs {
local CHECKDIR exitStatus TOTAL SEEN f VERDICT WHY SHOWN FOLDER PERCENTAGE NEWPERCENTAGE LASTFOLDER BUTTON
local LISTFILE="$CONFDIR/tmp/check-flacs.txt" STARTSFILE="$CONFDIR/tmp/check-starts.txt" LENGTHSFILE="$CONFDIR/tmp/check-lengths.txt"
local TALLYFILE="$CONFDIR/tmp/check-tally.txt" SCREENFILE="$CONFDIR/tmp/check-report.txt" REPORT="$HOME/semplice-superflac-report.txt"

# Which folder? Unlike the working folder, it needn't have FLACs in it directly: anywhere beneath it will do
# -----------------------------------------------------------------------------------------
while true; do
  CHECKDIR=$(dialog --backtitle "Semplice SuperFLAC Integrity Testing" --title " Check which folder, and all folders within it? " --dselect "$(pwd)/" $PICKHEIGHT 80 3>&1 1>&2 2>&3 3>&- )
  exitStatus=$?
  if [[ $exitStatus -ne 0 || -z $CHECKDIR ]]; then return; fi               # Cancel or Esc
  if [[ $CHECKDIR != "/" ]]; then CHECKDIR="${CHECKDIR%/}"; fi
  if [[ -d $CHECKDIR && -r $CHECKDIR ]]; then break; fi
  dialog --stdout --backtitle "Semplice SuperFLAC Integrity Testing" --title " Folder Not Found! " --msgbox "\nThat folder does not exist or cannot be read:\n\n$CHECKDIR" 10 80
done

# Find the FLACs, then check them one at a time. The names are kept null-separated, so that any character is safe
# -----------------------------------------------------------------------------------------
MESSAGE="Looking for FLACs. Please wait…  "
find "$CHECKDIR" -type f -iname '*.flac' ! -name '._*' -print0 2>/dev/null > "$LISTFILE" & spinner
if LC_ALL=C sort -zf "$LISTFILE" > "$LISTFILE.sorted" 2>/dev/null; then mv "$LISTFILE.sorted" "$LISTFILE"; else rm -f "$LISTFILE.sorted"; fi    # Alphabetical order
TOTAL=$(($(tr -cd '\0' < "$LISTFILE" | wc -c)))
if [[ $TOTAL -eq 0 ]]; then
  rm -f "$LISTFILE"
  dialog --stdout --backtitle "Semplice SuperFLAC Integrity Testing" --title " No FLACs Found! " --msgbox "\nThere are no FLACs in that folder, nor in any folder within it." 8 80
  return
fi

: > "$STARTSFILE"; : > "$LENGTHSFILE"; : > "$TALLYFILE"
SEEN=0; PERCENTAGE=-1; LASTFOLDER=""
while IFS= read -r -d '' f <&4; do
  show_check_progress
  SEEN=$((SEEN+1))
  IFS=$'\037' read -r VERDICT WHY < <(check_one_superflac "$f")
  echo "${VERDICT:-none}" >> "$TALLYFILE"
  if [[ $VERDICT == "starts" || $VERDICT == "lengths" ]]; then
    SHOWN="${f#"${CHECKDIR%/}"/}"                                           # A recording's folder is enough to identify it, if the FLAC is named after it
    FOLDER="${SHOWN%/*}"; if [[ $SHOWN == */* && ${SHOWN##*/} == "${FOLDER##*/}"* ]]; then SHOWN="$FOLDER"; fi
    if [[ $VERDICT == "starts" ]]; then printf '%s\037%s\n' "$SHOWN" "$WHY" >> "$STARTSFILE"; else printf '%s\037%s\n' "$SHOWN" "$WHY" >> "$LENGTHSFILE"; fi
  fi
done 4< "$LISTFILE"
tput cvvis

function show_faults { sort "$1" | awk -F '\037' '{ printf "  %s\n     %s\n", $1, $2 }'; }       # In alphabetical order
function count_line { printf '%-49s%7s\n' "$@"; }                                              # Labels, then numbers lined up on the right
function tally { local COUNT; COUNT=$($GREPPROG -cx "$1" "$TALLYFILE"); echo "$COUNT"; }
local GOOD NONE OTHER STARTS LENGTHS COUNTTEXT
local -a COUNTS
GOOD=$(tally good); NONE=$(tally none); OTHER=$(tally other); STARTS=$(tally starts); LENGTHS=$(tally lengths)

# Nothing wrong: say so, and leave no report behind that might be mistaken for a current one
# -----------------------------------------------------------------------------------------
if [[ $((STARTS+LENGTHS)) -eq 0 ]]; then
  rm -f "$REPORT" "$LISTFILE" "$STARTSFILE" "$LENGTHSFILE" "$TALLYFILE"
  if [[ $((GOOD+OTHER)) -eq 0 ]]; then
    dialog --stdout --backtitle "Semplice SuperFLAC Integrity Testing" --title " No SuperFLACs Found " --msgbox "\nFLACs checked: $TOTAL\n\nNone of them is a SuperFLAC, so there was nothing to check." 10 80
  else
    COUNTS=("FLACs checked:" "$TOTAL" "FLACs without a cuesheet:" "$NONE")
    if [[ $OTHER -gt 0 ]]; then COUNTS+=("Cuesheets not made by Semplice, so not checked:" "$OTHER"); fi
    COUNTS+=("SuperFLACs with nothing wrong:" "$GOOD")
    COUNTTEXT=$(count_line "${COUNTS[@]}")                                    # dialog wants its line breaks as a typed \n, not real ones
    dialog --stdout --no-collapse --backtitle "Semplice SuperFLAC Integrity Testing" --title " No Faulty SuperFLACs Found " --msgbox "\n${COUNTTEXT//$'\n'/\\n}\n\nNo faulty SuperFLACs were found." 12 80
  fi
  return
fi

# Otherwise, write the report, show it, and keep a copy in the home folder
# -----------------------------------------------------------------------------------------
{
  echo "Semplice check for faulty SuperFLACs: $(date '+%Y-%m-%d %H:%M')"
  echo "Folder checked: $CHECKDIR"
  echo "This report has been saved as $REPORT"
  echo
  count_line "FLACs checked:" "$TOTAL" "SuperFLACs with nothing wrong:" "$GOOD" "SuperFLACs with wrong start times:" "$STARTS" \
    "SuperFLACs whose lengths don't add up:" "$LENGTHS" "Cuesheets not made by Semplice, so not checked:" "$OTHER" "FLACs without a cuesheet:" "$NONE"
  if [[ $LENGTHS -gt 0 ]]; then
    echo; echo "LENGTHS THAT DON'T ADD UP"
    echo "Some music may be missing. Compare how long each one lasts with its CD or booklet."; echo
    show_faults "$LENGTHSFILE"
  fi
  if [[ $STARTS -gt 0 ]]; then
    echo; echo "WRONG START TIMES"
    echo "The music is all there and plays properly, but would be split in the wrong places."; echo
    show_faults "$STARTSFILE"
  fi
} > "$SCREENFILE"
if ! cp "$SCREENFILE" "$REPORT" 2>/dev/null; then $SEDPROG -i '/^This report has been saved as /d' "$SCREENFILE"; fi
while true; do                                                              # As the metadata listing does it: the Help button is relabelled
  dialog --backtitle "Semplice SuperFLAC Integrity Testing" --title " Faulty SuperFLACs Found: $((STARTS+LENGTHS)) " --exit-label "OK" \
         --help-button --help-label " Copy to Clipboard " --textbox "$SCREENFILE" 20 95
  BUTTON=$?
  if [[ $BUTTON -eq 1 || $BUTTON -eq 2 ]]; then                             # The second button is 1 or 2, depending on the version of dialog
    copy_to_clipboard "$SCREENFILE"
    dialog --backtitle "Semplice SuperFLAC Integrity Testing" --title " Copied " --msgbox "\nThe entire report has been copied to the clipboard." 7 70
  else
    break
  fi
done
rm -f "$LISTFILE" "$STARTSFILE" "$LENGTHSFILE" "$TALLYFILE" "$SCREENFILE"
}

source "$CONFDIR/bin/semspin.sh"
check_superflacs
