#!/usr/bin/env bash
####################################################################
#
# semcuee: routine for editing an embedded cuesheet
#
####################################################################
source "$CONFDIR/bin/semtput.sh" 
unset CUESHEET
CUEEDIT="$CONFDIR/tmp/cuesheet-$$.cue"            # This session's own working file. Not .txt: quitting any Semplice session deletes every .txt file in tmp
rm -f "$CUEEDIT"

function cuesheet_edit {
local g CUEELSEWHERE=0

# First, extract the cuesheet to a working file, assuming one exists
# -----------------------------------------------------------------------------------------
f=$(ls *.flac 2>/dev/null | head -1)
if ! [[ -z $f ]]; then
  CUESHEET=$(metaflac $UTFCHARS --show-tag=CUESHEET "$f")
  CUESHEET="${CUESHEET#*=}"                       # Strip only the leading CUESHEET=, so lines containing '=' survive intact
fi

# If a cuesheet exists, open it in an editor
# -----------------------------------------------------------------------------------------
if ! [[ -z $CUESHEET ]]; then
  echo "$CUESHEET" > "$CUEEDIT"
  tput cvvis
  # Wider but shorter than Semplice's 103x28, in Semplice's own WezTerm settings (so the same font and spacing), as the
  # SACD ripper's window is: whichever window is in front, part of the other still shows
  EDITSIZE=()
  if [[ -f $HOME/.semplice.lua ]]; then EDITSIZE+=(--config-file "$HOME/.semplice.lua"); fi
  EDITSIZE+=(--config initial_cols=115 --config initial_rows=20)
  "${WEZTERM_EXECUTABLE:-wezterm}" "${EDITSIZE[@]}" start --always-new-process -- "$EDITOR" "$CUEEDIT" 2>/dev/null    # Separate window; waits until it is closed
else
  # Only the first FLAC was looked at, as a SuperFLAC should be the only one in its folder. If one of the others has a cuesheet,
  # say what the matter is, rather than claim that there isn't one
  for g in *.flac; do
    if [[ -f $g && -n $(metaflac $UTFCHARS --show-tag=CUESHEET "$g" 2>/dev/null) ]]; then CUEELSEWHERE=1; break; fi
  done
  if [[ $CUEELSEWHERE -eq 1 ]]; then
    dialog --stdout --backtitle "Semplice FLAC Tagging" --title " More Than One FLAC! " --msgbox "\nThis folder contains more than one FLAC. A SuperFLAC should be in a folder of its own: move it into one, or remove the per-track FLACs, then try again." 9 80
  else
    dialog --stdout --backtitle "Semplice FLAC Tagging" --title " Error! " --msgbox "\nThere is no embedded cuesheet to edit here!" 8 80
  fi
fi
}

cuesheet_edit
if [[ -f $CUEEDIT ]]; then   # Only save if a cuesheet was found and opened for editing
  # Ask before storing: a graphical editor hands the file over and returns at once, so its window closing
  # doesn't mean the editing is finished. The working file stays put until they choose.
  dialog --backtitle "Semplice FLAC Tagging" --title " Edit Embedded Cuesheet " --yes-label " Store " --no-label " Discard " \
         --yesno "\nWhen you've finished editing the cuesheet and saved it, choose Store to write it into the FLAC, or Discard to leave the FLAC as it was." 9 80
  if [[ $? -eq 0 ]]; then
    # Remove the old cuesheet and add the new one in a single command: if the new one can't be added, metaflac leaves the FLAC
    # exactly as it was. An empty file would count as a cuesheet with nothing in it, so that is refused as well.
    if ! $GREPPROG -q '[^[:space:]]' "$CUEEDIT" 2>/dev/null; then
      CUEERROR="The edited cuesheet is empty."
    else
      CUEERROR=$(metaflac $UTFCHARS --remove-tag=CUESHEET --set-tag-from-file=CUESHEET="$CUEEDIT" "$f" 2>&1) && CUEERROR=""
    fi
    if [[ -n $CUEERROR ]]; then
      CUEKEPT=""
      if [[ -s $CUEEDIT ]] && cp "$CUEEDIT" "$HOME/semplice-edited-cuesheet.txt" 2>/dev/null; then
        CUEKEPT="\n\nYour edited version has been saved as $HOME/semplice-edited-cuesheet.txt"
      fi
      dialog --backtitle "Semplice FLAC Tagging" --title " Cuesheet Not Stored! " \
             --msgbox "\nThe edited cuesheet could not be stored, so the FLAC still has its original one.\n\n${CUEERROR//\\/}$CUEKEPT" 15 80
    fi
  fi
  rm -f "$CUEEDIT"
fi
