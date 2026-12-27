#!/usr/bin/env bash
####################################################################
#
# A function to write various menu options onto the screen
#
####################################################################
source "$CONFDIR/bin/semtput.sh"
SPACER="      "
escape_char=$(printf "\u1b")

function basename {
  # Uses Bash built-in, so no call to external basename utility needed
  local path="${1%/}"
  echo "${path##*/}"    
}

function dirname {
  # Uses Bash built-in, so no call to external dirname utility needed
  local path="${1%/}"
  echo "${path%/*}"    
}

if [[ $1 == "tag" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $DRAWLINES; echo -en "\e[7mTagging\e[0m"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "A"; tput setaf $DRAWLINES; echo -en "udio Processing"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "S"; tput setaf $DRAWLINES; echo -en "uperFLAC"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "R"; tput setaf $DRAWLINES; echo -en "ipping"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "M"; tput setaf $DRAWLINES; echo -en "iscellaneous"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "Q"; tput setaf $DRAWLINES; echo -en "uit"
  # ======================================================================================================
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup  8 4; tput setaf $MAINTEXT; echo "1) Auto-Tagging"
  tput cup  9 4; echo "2) Set recording-wide tags"
  tput cup 10 4; echo "3) Set track titles"
  tput cup 11 4; echo "4) Renumber tracks"
  tput cup 12 4; echo "5) Embed album art"
  tput cup 13 4; echo "6) Set custom tags"
  tput cup 14 4; echo "7) View all current metadata"
  tput cup 15 4; echo "8) Extract album art (from first FLAC)"
  tput cup 16 4; echo "9) Edit embedded cuesheet"
  tput cup 18 4; echo -e "W) Change Working Folder"
  tput cup 19 4; echo -e "F) Open File Manager"
  tput cup 20 4; echo -e "K) Clean FLAC tags in current folder"
  tput cup 22 4; tput setaf $ALERT; echo -e "X) Exit the program"

  until [[ $option == "q" ]]; do
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
  "" ) f=$(find "$(pwd)" -maxdepth 1 -name "*.flac" ! -name '._*' | sort | head -n 1)
       if [[ -w $f ]]; then
         source "$CONFDIR/bin/semtags.sh" auto meta;
         AUTOMODE=1; source "$CONFDIR/bin/semtrks.sh"
         { MENUNEXT=tag; break; }
       else
         if [[ -z $f ]]; then NOWRITEMSG="There are no FLACs in this folder, so Semplice cannot continue."; else NOWRITEMSG="There are files in this folder of FLACs that are not writeable, so Semplice cannot continue."; fi
         dialog --title "Semplice Album Tags" --msgbox "\\n\\n$NOWRITEMSG\\n\\nClick OK to return to the main menu." 12 70
         { MENUNEXT=tag; break; }
       fi
       ;;
    1) f=$(find "$(pwd)" -maxdepth 1 -name "*.flac" ! -name '._*' | sort | head -n 1)
       if [[ -w $f ]]; then
         source "$CONFDIR/bin/semtags.sh" auto meta;
         AUTOMODE=1; source "$CONFDIR/bin/semtrks.sh"
         { MENUNEXT=tag; break; }
       else
         if [[ -z $f ]]; then NOWRITEMSG="There are no FLACs in this folder, so Semplice cannot continue."; else NOWRITEMSG="There are files in this folder of FLACs that are not writeable, so Semplice cannot continue."; fi
         dialog --title "Semplice Album Tags" --msgbox "\\n\\n$NOWRITEMSG\\n\\nClick OK to return to the main menu." 12 70
         { MENUNEXT=tag; break; }
       fi
       ;;
    2 ) source "$CONFDIR/bin/semtags.sh"; { MENUNEXT=tag; break; };;
    3 ) AUTOMODE=0; BREAKME=0; source "$CONFDIR/bin/semtrks.sh"; { MENUNEXT=tag; break; };;
    4 ) source "$CONFDIR/bin/semrenum.sh"; { MENUNEXT=tag; break; };;
    5 ) source "$CONFDIR/bin/semart.sh"; { MENUNEXT=tag; break; };;
    6 ) source "$CONFDIR/bin/semcus.sh"; { MENUNEXT=tag; break; };;
    7 ) source "$CONFDIR/bin/semmeta.sh"; { MENUNEXT=tag; break; };;
    8 ) source "$CONFDIR/bin/semxart.sh"; { MENUNEXT=tag; break; };;
    9 ) source "$CONFDIR/bin/semcuee.sh"; { MENUNEXT=tag; break; };;
    W|w ) source "$CONFDIR/bin/semdir.sh" flaconly; cd "$WORKINGDIR"; { MENUNEXT=tag; break; } ;;
    F|f ) if [[ $OSFAMILY == "MACOS" ]]; then open "."; else xdg-open "." 2>/dev/null; fi; ;;
    K|k ) source "$CONFDIR/bin/semclean.sh"; warn_corrupt; { MENUNEXT=tag; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=quit; break; };;
    '[C') MENUNAV=1; { MENUNEXT=audio; break; };;
    * ) A=1;;
  esac
  done

elif [[ $1 == "audio" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $HOTKEY; echo -en "T"; tput setaf $DRAWLINES; echo -en "agging"; echo -en "$SPACER"
  tput setaf $DRAWLINES; echo -en "\e[7mAudio Processing\e[0m"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "S"; tput setaf $DRAWLINES; echo -en "uperFLAC"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "R"; tput setaf $DRAWLINES; echo -en "ipping"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "M"; tput setaf $DRAWLINES; echo -en "iscellaneous"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "Q"; tput setaf $DRAWLINES; echo -en "uit"
  # ======================================================================================================  
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup  8 4; tput setaf $MAINTEXT; echo -e "1) Boost volume"
  tput cup  9 4; echo "2) Convert between audio formats"
  tput cup 10 4; echo "3) Spectrum Analysis (FLACs only)"
  tput cup 11 4; echo "4) Remove ReplayGain tags from FLACs"
  tput cup 13 4; echo -e "W) Change Working Folder"
  tput cup 14 4; echo -e "F) Open File Manager"
  tput cup 15 4; echo -e "K) Clean FLAC tags in current folder"
  tput cup 22 4; tput setaf $ALERT; echo -e "X) Exit the program"

  until [[ $option == "q" ]]; do
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
   "" ) source "$CONFDIR/bin/semmaxv.sh"; { MENUNEXT=audio; break; };;
    1 ) source "$CONFDIR/bin/semmaxv.sh"; { MENUNEXT=audio; break; };;
    2 ) source "$CONFDIR/bin/semconv.sh"; { MENUNEXT=audio; break; };;
    3 ) source "$CONFDIR/bin/semspec.sh"; { MENUNEXT=audio; break; };;
    4 ) metaflac --remove-replay-gain *.flac 2>/dev/null
        dialog --stdout --backtitle "Semplice FLAC Volume Un-Boosting" --title " ReplayGain Tags Removed " --msgbox "\nAll FLACs have had their metadata volume-boosting tags removed: \n\nClick OK to return to the main menu." 9 80
        { MENUNEXT=audio; break; };;
    W|w ) source "$CONFDIR/bin/semdir.sh"; cd "$WORKINGDIR"; { MENUNEXT=audio; break; };;
    F|f ) if [[ $OSFAMILY == "MACOS" ]]; then open "."; else xdg-open "." 2>/dev/null; fi; ;;
    K|k ) source "$CONFDIR/bin/semclean.sh"; warn_corrupt; { MENUNEXT=audio; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=tag; break; };;
    '[C') MENUNAV=1; { MENUNEXT=super; break; };;
    * ) A=1;;
  esac
  done

elif [[ $1 == "super" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $HOTKEY; echo -en "T"; tput setaf $DRAWLINES; echo -en "agging"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "A"; tput setaf $DRAWLINES; echo -en "udio Processing"; echo -en "$SPACER"
  tput setaf $DRAWLINES; echo -en "\e[7mSuperFLAC\e[0m"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "R"; tput setaf $DRAWLINES; echo -en "ipping"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "M"; tput setaf $DRAWLINES; echo -en "iscellaneous"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "Q"; tput setaf $DRAWLINES; echo -en "uit"
  # ======================================================================================================
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup  8 4; tput setaf $MAINTEXT; echo -e "1) Merge tracks into SuperFLAC"
  tput cup  9 4; echo "2) Split FLAC out into separate tracks"
  tput cup 10 4; echo "3) Edit embedded Cuesheet"
  tput cup 11 4; echo "4) Check collection for faulty SuperFLACs"
  tput cup 13 4; echo -e "W) Change Working Folder"
  tput cup 14 4; echo -e "F) Open File Manager"
  tput cup 15 4; echo -e "K) Clean FLAC tags in current folder"
  tput cup 22 4; tput setaf $ALERT; echo -e "X) Exit the program"
  
  until [[ $option == "q" ]]; do
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
   "" ) source "$CONFDIR/bin/semcaom.sh"; { MENUNEXT=super; break; };;
    1 ) source "$CONFDIR/bin/semcaom.sh"; { MENUNEXT=super; break; };;
    2 ) source "$CONFDIR/bin/semcaos.sh"; { MENUNEXT=super; break; };;
    3 ) source "$CONFDIR/bin/semcuee.sh"; { MENUNEXT=super; break; };;
    4 ) source "$CONFDIR/bin/semcheck.sh"; { MENUNEXT=super; break; };;
    W|w ) source "$CONFDIR/bin/semdir.sh" flaconly; cd "$WORKINGDIR"; { MENUNEXT=super; break; } ;;
    F|f ) if [[ $OSFAMILY == "MACOS" ]]; then open "."; else xdg-open "." 2>/dev/null; fi; ;;
    K|k ) source "$CONFDIR/bin/semclean.sh"; warn_corrupt; { MENUNEXT=super; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=audio; break; };;
    '[C') MENUNAV=1; { MENUNEXT=rip; break; };;
    * ) A=1;;
  esac
  done

elif [[ $1 == "rip" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $HOTKEY; echo -en "T"; tput setaf $DRAWLINES; echo -en "agging"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "A"; tput setaf $DRAWLINES; echo -en "udio Processing"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "S"; tput setaf $DRAWLINES; echo -en "uperFLAC"; echo -en "$SPACER"
  tput setaf $DRAWLINES; echo -en "\e[7mRipping\e[0m"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "M"; tput setaf $DRAWLINES; echo -en "iscellaneous"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "Q"; tput setaf $DRAWLINES; echo -en "uit"
  # ======================================================================================================
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup  8 4; tput setaf $MAINTEXT; echo -e "1) Rip CD"
  tput cup  9 4; echo -e "2) Specify Optical Drive"
  tput cup 10 4; echo -e "3) Configure AccurateRip"
  tput cup 11 4; echo -e "4) Rip an SACD"
  tput cup 13 4; echo -e "W) Change Working Folder"
  tput cup 14 4; echo -e "F) Open File Manager"
  tput cup 15 4; echo -e "K) Clean FLAC tags in current folder"
  tput cup 22 4; tput setaf $ALERT; echo -e "X) Exit the program"

  until [[ $option == "q" ]]; do
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
   "" ) clear; source "$CONFDIR/bin/semrip.sh"; { MENUNEXT=rip; break; } ;;
    1 ) clear; source "$CONFDIR/bin/semrip.sh"; { MENUNEXT=rip; break; } ;;
    2 ) clear; source "$CONFDIR/bin/semdevpick.sh"; { MENUNEXT=rip; break; } ;;
    3 ) clear; source "$CONFDIR/bin/semkeydisc.sh"; { MENUNEXT=rip; break; } ;;
    4 ) clear; source "$CONFDIR/bin/semsacd.sh"; { MENUNEXT=rip; break; } ;;
    W|w ) source "$CONFDIR/bin/semdir.sh"; cd "$WORKINGDIR"; { MENUNEXT=rip; break; } ;;
    F|f ) if [[ $OSFAMILY == "MACOS" ]]; then open "."; else xdg-open "." 2>/dev/null; fi; ;;
    K|k ) source "$CONFDIR/bin/semclean.sh"; warn_corrupt; { MENUNEXT=rip; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=super; break; };;
    '[C') MENUNAV=1; { MENUNEXT=misc; break; };;
    * ) A=1;;
  esac
  done

elif [[ $1 == "misc" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $HOTKEY; echo -en "T"; tput setaf $DRAWLINES; echo -en "agging"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "A"; tput setaf $DRAWLINES; echo -en "udio Processing"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "S"; tput setaf $DRAWLINES; echo -en "uperFLAC"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "R"; tput setaf $DRAWLINES; echo -en "ipping"; echo -en "$SPACER"
  tput setaf $DRAWLINES; echo -en "\e[7mMiscellaneous\e[0m"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "Q"; tput setaf $DRAWLINES; echo -en "uit"
  # ======================================================================================================
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup  8 4; tput setaf $MAINTEXT; echo -e "1) Edit Configuration File"
  tput cup  9 4; echo "2) Display software licence"
  tput cup 10 4; echo "3) Change the program colour scheme"
  tput cup 11 4; echo "4) Check for a newer version"
  tput cup 13 4; echo -e "W) Change Working Folder"
  tput cup 14 4; echo -e "F) Open File Manager"
  tput cup 15 4; echo -e "K) Clean FLAC tags in current folder"
  tput cup 22 4; tput setaf $ALERT; echo -e "X) Exit the program"

  until [[ $option == "q" ]]; do
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
   "" ) source "$CONFDIR/bin/semconf.sh"; { MENUNEXT=misc; break; };;
    1 ) source "$CONFDIR/bin/semconf.sh"; { MENUNEXT=misc; break; };;
    2 ) if [[ ! -d "$CONFDIR/tmp" ]]; then mkdir -p "$CONFDIR/tmp"; fi
        # As Giocoso and Niente: fetched from main (the release), trying up to five times; only a non-empty file counts
        if [[ ! -s "$CONFDIR/tmp/license.txt" ]]; then
          for attempt in {1..5}; do
            if wget -q --tries=1 "https://raw.githubusercontent.com/dizwell/semplice4/main/LICENSE" -O "$CONFDIR/tmp/license.txt" && [[ -s "$CONFDIR/tmp/license.txt" ]]; then
              break
            fi
            sleep 1
          done
        fi
        if [[ -s "$CONFDIR/tmp/license.txt" ]]; then
          fmt -w 90 < "$CONFDIR/tmp/license.txt" > "$CONFDIR/tmp/licensewrapped.txt"
          $SEDPROG -i 's/\\n/\n/g' "$CONFDIR/tmp/licensewrapped.txt"  # Sorts out spurious extra blank lines, replacing them with singles
          $SEDPROG -i '1s/^/\n/' "$CONFDIR/tmp/licensewrapped.txt"    # Add a blank line to the start of the file for appearance's sake
          dialog --backtitle "Semplice GPL v2 Software Licence" --title " Text of the GPLv2 Licence " --ok-label "OK" --extra-button --extra-label "Cancel" --textbox "$CONFDIR/tmp/licensewrapped.txt" 20 95
        else
          rm -f "$CONFDIR/tmp/license.txt"
          dialog --backtitle "Semplice GPL v2 Software Licence" --title " Licence Download Failed! " --msgbox "\nThe licence text could not be downloaded. Please check your internet connection and try again." 9 70
        fi
        { MENUNEXT=misc; break; } ;;
    3 ) source "$CONFDIR/bin/semcolour.sh"; { MENUNEXT=misc; break; };;
    4 ) check_new_version; { MENUNEXT=misc; break; };;
    W|w ) source "$CONFDIR/bin/semdir.sh"; cd "$WORKINGDIR"; { MENUNEXT=misc; break; } ;;
    F|f ) if [[ $OSFAMILY == "MACOS" ]]; then open "."; else xdg-open "." 2>/dev/null; fi; ;;
    K|k ) source "$CONFDIR/bin/semclean.sh"; warn_corrupt; { MENUNEXT=misc; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=rip; break; };;
    '[C') MENUNAV=1; { MENUNEXT=quit; break; };;
    * ) A=1;;
  esac
  done

elif [[ $1 == "quit" ]]; then
  # ======================================================================================================
  tput cup  5 4
  tput setaf $HOTKEY; echo -en "T"; tput setaf $DRAWLINES; echo -en "agging"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "A"; tput setaf $DRAWLINES; echo -en "udio Processing"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "S"; tput setaf $DRAWLINES; echo -en "uperFLAC"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "R"; tput setaf $DRAWLINES; echo -en "ipping"; echo -en "$SPACER"
  tput setaf $HOTKEY; echo -en "M"; tput setaf $DRAWLINES; echo -en "iscellaneous"; echo -en "$SPACER"
  tput setaf $DRAWLINES; echo -en "\e[7mQuit\e[0m"
  # ======================================================================================================
  DISPLAYNAME=$(basename "$(pwd)"); DISPLAYNAME=$(echo $DISPLAYNAME | awk -F '/' '{print $NF}') 
  if [[ ${#DISPLAYNAME} -gt 70 ]]; then DISPLAYNAME="${DISPLAYNAME: -70}"; fi
  tput cup  3 4; tput setaf $LOGO; echo -en "Working folder: "; tput setaf $INFOTEXT; echo -en "…/$DISPLAYNAME"
  tput cup 8 4; tput setaf $MAINTEXT; echo -e "1) Quit with Post-Processing"
  tput cup 9 4; echo "2) Quit with no file processing"
  
  while true; do                                   # Only the listed keys do anything here
  tput cup 25 4; tput setaf $MAINTEXT; echo -n "Type a menu item: "; tput setaf $SPINNER;
  tput cup 25 24; tput cvvis; read -n 1 -s -r option
  if [[ $option == $escape_char ]]; then
    read -rsn2 option
  fi
  case $option in
   "" ) source "$CONFDIR/bin/semquit.sh" clean; { MENUNEXT=quit; break; } ;;
    1 ) source "$CONFDIR/bin/semquit.sh" clean; { MENUNEXT=quit; break; } ;;
    2 ) source "$CONFDIR/bin/semquit.sh" noclean; { MENUNEXT=quit; break; } ;;
    R|r ) MENUNAV=1; { MENUNEXT=rip; break; };;
    T|t ) MENUNAV=1; { MENUNEXT=tag; break; };;
    S|s ) MENUNAV=1; { MENUNEXT=super; break; };;
    A|a ) MENUNAV=1; { MENUNEXT=audio; break; };;
    M|m ) MENUNAV=1; { MENUNEXT=misc; break; };;
    X|x ) exit_program ;;                      # Same tidy exit as Ctrl+C (no tag cleaning)
    Q|q ) MENUNAV=1; { MENUNEXT=quit; break; };;
    '[D') MENUNAV=1; { MENUNEXT=misc; break; };;
    '[C') MENUNAV=1; { MENUNEXT=tag; break; };;
    * ) A=1;;
  esac
  done
fi
