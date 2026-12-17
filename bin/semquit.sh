#!/usr/bin/env bash
####################################################################
#
# semquit: routine for exiting, with or without tag cleaning.
# The cleaning itself is done by semclean.sh (the same code the K
# menu option uses). Quitting with post-processing adds a warning
# about any files with checksum mismatches, and renames files to
# include bit-depth and sample rate if NAMEBITS is set.
#
####################################################################
source "$CONFDIR/bin/semspin.sh"
source "$CONFDIR/bin/semtput.sh"

function nice_exit {
# Clean up any temporary working files that may have been produced
clear
rm -f "$CONFDIR/tmp/"*.txt 2>/dev/null
tput sgr0
tput cvvis
exit 0
}


if [[ $1 == "clean" ]]; then
  countflac=$(find . -maxdepth 1 -type f -name "*.flac" ! -name '._*' | wc -l)
  if [[ $countflac -gt 0 ]]; then
    source "$CONFDIR/bin/semclean.sh"                                         # The same cleaning as the K menu option
    warn_corrupt
    add_bits_to_names
    rm -f "$CONFDIR/tmp/cleanart.jpg" "$CONFDIR/tmp/cleancue.txt" "$CONFDIR/tmp/cleantag.txt" 2>/dev/null
    dialog --stdout --backtitle "Semplice Digital Music Manager" --title " Quitting Semplice! " --msgbox "\nAll metadata tags have been cleaned.\n\nThank you for using Semplice!" 10 80
  fi
fi

nice_exit
