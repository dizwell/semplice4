#!/usr/bin/env bash
####################################################################
#
# semrenum: routine for renumbering tracks from a specified
# starting point. Files are renamed to match, using the track
# title as well as the new track number, if it exists.
#
####################################################################
# Check the first FLAC for writeability
f=$(find "$(pwd)" -maxdepth 1 -name "*.flac" ! -name '._*' | sort | head -n 1)
if [[ -w $f ]]; then
  :
else
  if [[ -z $f ]]; then NOWRITEMSG="There are no FLACs in this folder, so Semplice cannot continue."; else NOWRITEMSG="There are files in this folder of FLACs that are not writeable, so Semplice cannot continue."; fi
  dialog --title " Semplice Track Renumbering " --msgbox "\\n\\n$NOWRITEMSG\\n\\nClick OK to return to the main menu." 12 70
  BREAKME=1
  return
fi

USRNUM=$(dialog --backtitle "Semplice FLAC Tagging" --title " Renumbering tracks " --inputbox "\n\nEnter a starting track number, between 1 and 99:" 12 90 3>&1 1>&2 2>&3 3>&-)
exitStatus=$?
if [[ $exitStatus -ne 0 ]]; then return; fi                                        # Cancel or Esc: leave everything as it is
RENUM_START=$USRNUM

if [[ -z $RENUM_START ]]; then RENUM_START=1; fi                                 # OK with an empty box: start from 1
if [[ $RENUM_START == *"+"* ]]; then RENUM_START="${RENUM_START//+}"; fi         # If they supply a "+", strip it
if [[ $RENUM_START == *"-"* ]]; then RENUM_START="${RENUM_START//-}"; fi         # If they supply a "-", strip it

if ! [[ $RENUM_START =~ ^[0-9]+$ ]] ; then                                       # If non-numeric characters are present, the default of 1 applies
  RENUM_START=1
fi
RENUM_START=$((10#$RENUM_START))                                                  # Force base 10: "08" or "09" would otherwise be read as (invalid) octal
if [[ $RENUM_START -lt 1 || $RENUM_START -gt 99 ]]; then RENUM_START=1; fi        # Outside the 1-99 range asked for, the default of 1 applies

TRACKNO=$RENUM_START

# First pass: give every FLAC a unique temporary name, in its current order. New names are built from
# the titles, so two tracks with the same title (or none) could otherwise land on a file not yet renamed.
# A SuperFLAC keeps its own name throughout (it is still numbered), so it simply takes its place in the order.
TMPNUM=0; RENUMORDER=()
for f in *.flac; do
  if is_superflac "$f"; then RENUMORDER+=("$f"); continue; fi
  TMPNUM=$((TMPNUM+1))
  mv -n "$f" "$(printf "semrenum-tmp-%03d" "$TMPNUM").flac.renum" 2>/dev/null
  RENUMORDER+=("$(printf "semrenum-tmp-%03d" "$TMPNUM").flac.renum")
done

# Second pass: every final name carries a different track number, so nothing can be overwritten
for f in "${RENUMORDER[@]}"; do
  [[ -f $f ]] || continue
  tag=TRACKNUMBER;metaflac $UTFCHARS "--remove-tag=$tag" "$f"
  tag=TRACKNUMBER;metaflac $UTFCHARS "--set-tag=$tag=$(clean_tag "$TRACKNO")" "$f"

  TRACKTITLE=$(get_tag TITLE "$f")
  if [[ -z $TRACKTITLE ]]; then
    TRACKTITLE="track"
  fi

  FILETITLE=$(tr '~#%&<>:"/\|?*' '_' <<< "$TRACKTITLE") # Make file names NTFS-safe
  BITSUFFIX=""
  if [[ $NAMEBITS -eq 1 ]]; then                                                 # Keep the bit-depth and sample rate in the name, if the configuration says to (as tagging does)
    BITSUFFIX=$(bits_suffix "$f")
  fi
  if [[ $f == semrenum-tmp-*.flac.renum ]]; then                                  # Only per-track FLACs are renamed: a SuperFLAC keeps its name
    mv -n "$f" "$(printf "%02d" "$TRACKNO") - $FILETITLE$BITSUFFIX.flac" 2>/dev/null
  fi
  TRACKNO=$((TRACKNO+1))
done
