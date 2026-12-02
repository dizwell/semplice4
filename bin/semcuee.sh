#!/usr/bin/env bash
####################################################################
#
# semcuee: routine for editing an embedded cuesheet
#
####################################################################
source "$CONFDIR/bin/semtput.sh" 
unset CUESHEET
rm -f "$CONFDIR/tmp/tmp_cuesheet.txt"

function cuesheet_edit {

# First, extract the cuesheet to a working file, assuming one exists
# -----------------------------------------------------------------------------------------
f=$(ls *.flac 2>/dev/null | head -1)
if ! [[ -z $f ]]; then
  CUESHEET=$(metaflac $UTFCHARS --show-tag=CUESHEET "$f")
  CUESHEET="${CUESHEET#*=}"                       # Strip only the leading CUESHEET=, so lines containing '=' survive intact
fi

# If a cuesheet exists, open it in an editor and then delete the original and replace
# -----------------------------------------------------------------------------------------
if ! [[ -z $CUESHEET ]]; then
  echo "$CUESHEET" > "$CONFDIR/tmp/tmp_cuesheet.txt"
  tput cvvis
  # Wider but shorter than Semplice's 103x28, in Semplice's own WezTerm settings (so the same font and spacing), as the
  # SACD ripper's window is: whichever window is in front, part of the other still shows
  EDITSIZE=()
  if [[ -f $HOME/.semplice.lua ]]; then EDITSIZE+=(--config-file "$HOME/.semplice.lua"); fi
  EDITSIZE+=(--config initial_cols=115 --config initial_rows=20)
  "${WEZTERM_EXECUTABLE:-wezterm}" "${EDITSIZE[@]}" start --always-new-process -- "$EDITOR" "$CONFDIR/tmp/tmp_cuesheet.txt" 2>/dev/null    # Separate window; waits until it is closed
else
  dialog --stdout --backtitle "Semplice FLAC Tagging" --title " Error! " --msgbox "\nThere is no embedded cuesheet to edit here!" 8 80
fi
}

cuesheet_edit
if [[ -f $CONFDIR/tmp/tmp_cuesheet.txt ]]; then   # Only save if a cuesheet was found and opened for editing
  # Ask before storing: a graphical editor hands the file over and returns at once, so its window closing
  # doesn't mean the editing is finished. The working file stays put until they choose.
  dialog --backtitle "Semplice FLAC Tagging" --title " Edit Embedded Cuesheet " --yes-label " Store " --no-label " Discard " \
         --yesno "\nWhen you've finished editing the cuesheet and saved it, choose Store to write it into the FLAC, or Discard to leave the FLAC as it was." 9 80
  if [[ $? -eq 0 ]]; then
    metaflac --remove-tag=CUESHEET "$f"
    metaflac $UTFCHARS --set-tag-from-file=CUESHEET="$CONFDIR/tmp/tmp_cuesheet.txt" "$f"
  fi
  rm -f "$CONFDIR/tmp/tmp_cuesheet.txt"
fi
