#!/usr/bin/env bash
####################################################################
#
# semsacd: wrapper for ripping an SACD from a player on the
# network to an ISO file. Relies on the sacd_extract program
# written by EuFlo, whose website can be visited at:
# https://github.com/EuFlo/sacd-ripper
# Semplice's copies of sacd_extract are built from that source by
# src/build-sacd_extract.sh, one per platform, in exec/.
#
####################################################################
source "$CONFDIR/bin/semtput.sh" 
badip=1

if [[ $OSFAMILY == "MACOS" ]]; then
  IFACE=$(route get default 2>/dev/null | awk '/interface:/{print $2}')
  IP=$(ifconfig "$IFACE" | awk '/inet / {print $2}' | cut -d. -f1-3)
else
  IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<NF; i++) if ($i == "src") {print $(i+1); exit}}' | cut -d. -f1-3)   # Address of the default-route connection only
fi

if [[ -f $CONFDIR/txt/sacdip.txt ]]; then
  PROPOSEDIP=$(cat $CONFDIR/txt/sacdip.txt)
else
  PROPOSEDIP="$IP."
fi

if [[ -f $CONFDIR/txt/sacddir.txt ]]; then
  PROPOSEDDIR=$(cat $CONFDIR/txt/sacddir.txt)
else
  PROPOSEDDIR="$HOME/"
fi

function ip_prompt {
# A one-field form, not an inputbox, so the field is highlighted while it has the focus
SACDIP=$(dialog --backtitle "Semplice SACD Ripping" --title " Enter IP Address of SACD Reader " --form "" 8 50 1 "IP address:" 1 1 "$PROPOSEDIP" 1 14 20 0 3>&1 1>&2 2>&3 3>&-)
exitStatus=$?                                        # 0 means user hit [OK] button. 1 means user hit [Cancel] button. 255 means user hit [Esc] key.
SACDIP="${SACDIP//[[:space:]]/}"                     # The form ends its answer with a newline
if [[ $exitStatus -eq 1 || $exitStatus -eq 255 ]]; then
  SACDIP="999.0.0.0"
fi
}

function rip_folder {
while :; do
RIPDIR=$(dialog --backtitle "Semplice SACD Ripping" --title " Please choose where to save your rips " --dselect "$PROPOSEDDIR" $PICKHEIGHT 80 3>&1 1>&2 2>&3 3>&- )
exitStatus=$?
if [[ $exitStatus -eq 1 || $exitStatus -eq 255 ]]; then
  RIPDIR=""                                           # Cancel or Esc: no folder, so the rip will not go ahead
  break
else
  if [[ -d "$RIPDIR" ]]; then
    RIPDIR="${RIPDIR%/}"; RIPDIR="${RIPDIR:-/}"         # No trailing slash (so no "Desktop//SACD_ISORIPS"), but keep a lone /
    echo "$RIPDIR" > "$CONFDIR/txt/sacddir.txt"
    break
  fi
fi
done
}

function validate_ip {
ip=$1

if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
  OIFS=$IFS
  IFS='.'
  ip=($ip)
  IFS=$OIFS
  [[ 10#${ip[0]} -le 255 && 10#${ip[1]} -le 255 && 10#${ip[2]} -le 255 && 10#${ip[3]} -le 255 ]]   # 10#: read 008 as 8, not as octal
  badip=$?
  if [[ $badip -eq 0 ]]; then                                             # Drop any leading zeros, so ping and the ripper see a normal address
    SACDIP="$((10#${ip[0]})).$((10#${ip[1]})).$((10#${ip[2]})).$((10#${ip[3]}))"
  fi
fi
}

function sacd_server_reachable {
# True if the SACD player's ripping server (port 2002, the one sacd_extract uses) accepts a connection within
# five seconds. A plain TCP connection in bash, deliberately not ping: MacOS can block ping from Semplice.app
# while the connection the ripper needs works fine, and a player can answer pings without its server running.
( exec 3<>"/dev/tcp/$1/2002" ) 2>/dev/null &
local pid=$! tenths=0
while kill -0 $pid 2>/dev/null; do
  if [[ $tenths -ge 50 ]]; then kill $pid 2>/dev/null; wait $pid 2>/dev/null; return 1; fi
  sleep 0.1; tenths=$((tenths + 1))
done
wait $pid
}

# SACDEXTRACT is sacd_extract-<macos|linux>-<arm64|x86_64>, set by semoscheck.sh
if [[ ! -x $SACDEXTRACT ]]; then
  dialog --stdout --backtitle "Semplice SACD Ripping" --title " SACD Ripper Missing " --msgbox "\nSemplice's SACD ripping program for this computer could not be found, so SACD ripping is not possible." 8 80
  return
fi
rip_folder
if [[ -z $RIPDIR ]]; then return; fi                  # Folder prompt cancelled: go back to the Ripping menu, creating nothing

# Sets up a permanent loop that persists until a valid IP address is provided
while [[ $badip -eq 1 ]]; do
  ip_prompt
  if [[ $SACDIP != "999.0.0.0" ]]; then
    TYPEDIP="$SACDIP"
    validate_ip $SACDIP
    if [[ $badip -eq 0 ]]; then echo "$TYPEDIP" > "$CONFDIR/txt/sacdip.txt"; fi   # Remember only a valid address (as typed), whether or not a player answers there
    GOODIP=1
  else
    GOODIP=0
    break
  fi
done


if [[ $GOODIP -eq 1 ]]; then
  if sacd_server_reachable "$SACDIP"; then
    tput cup 25 4; echo -e "Invoking the SACD ripper in another terminal session..."
    if ! [[ -d "$RIPDIR"/SACD_ISORIPS ]]; then mkdir "$RIPDIR"/SACD_ISORIPS 2>/dev/null; fi 
    # The ripper runs in its own WezTerm window (all platforms), which stays open until Enter is pressed
    RIPCMD='"$0" -i "$1":2002 -I -z -2 -A -a -b -o "$2"; echo; read -rp "SACD ripping has finished. Press Enter to close this window. "'
    # Wider but shorter than Semplice's 103x28, in Semplice's own WezTerm settings (so the same font and spacing):
    # whichever window is in front, part of the other still shows
    RIPSIZE=()
    if [[ -f $HOME/.semplice.lua ]]; then RIPSIZE+=(--config-file "$HOME/.semplice.lua"); fi
    RIPSIZE+=(--config initial_cols=115 --config initial_rows=20)
    OPENED=0
    if [[ $OSFAMILY == "MACOS" ]]; then
      # MacOS: open the window through WezTerm's own app. Started as a child of Semplice.app, MacOS refuses the
      # ripper's connection to the player ("No route to host"); through WezTerm's app it is allowed. -W: wait
      # for the window to close, as before. MacPorts and Homebrew both work: use the app WezTerm runs from.
      WEZAPP="${WEZTERM_EXECUTABLE%%/Contents/MacOS/*}"
      if ! [[ $WEZAPP == *.app && -d $WEZAPP ]]; then WEZAPP="WezTerm"; fi
      open -W -n -a "$WEZAPP" --args "${RIPSIZE[@]}" start -- bash -c "$RIPCMD" "$SACDEXTRACT" "$SACDIP" "$RIPDIR/SACD_ISORIPS" 2>/dev/null && OPENED=1
    fi
    if [[ $OPENED -eq 0 ]]; then
      "${WEZTERM_EXECUTABLE:-wezterm}" "${RIPSIZE[@]}" start --always-new-process -- bash -c "$RIPCMD" "$SACDEXTRACT" "$SACDIP" "$RIPDIR/SACD_ISORIPS" 2>/dev/null
    fi
  else
    dialog --stdout --backtitle "Semplice SACD Ripping" --title " Networking Error! " --msgbox "\nAn SACD ripping server cannot be contacted at this IP address." 8 80
  fi
fi
