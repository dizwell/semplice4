#!/usr/bin/env bash
####################################################################
#
# semfunctions: functions shared by Semplice's scripts. Loaded once,
# at start-up, by semplice4.sh (as Giocoso's giofunctions.sh is).
#
####################################################################

# flatten_lines: reads text on stdin and returns it as a single line. Each line break becomes
# one space; spaces either side of a join are trimmed so words never abut and never double up;
# blank lines and carriage returns are dropped.
function flatten_lines {
awk '{ sub(/\r$/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "")
       if ($0 == "") next
       out = (n++ ? out " " : "") $0 }
     END { printf "%s", out }'
}

# to_nfc: on macOS, converts text read from standard input into 'composed' Unicode (NFC), so
# an accented letter is stored as one character rather than a letter plus a separate accent mark.
# Typed text on macOS can arrive decomposed. Uses the Perl that comes with macOS (Encode and Unicode::Normalize,
# standard since Perl 5.8), not ICU's uconv, which mishandles Japanese kana and returns nothing for text with a bad byte.
# Text that isn't valid UTF-8 is left exactly as it was. Elsewhere, or if Perl is missing, text passes through unchanged.
function clean_tag {
# A tag value as Semplice writes it: no pipes or backslashes (no classical tag needs them, and they upset tools that use
# them as separators or escape characters, such as Giocoso's database refresh), any stray line break becomes a space, and runs of spaces become one.
local v="$1"
v="${v//|/}"; v="${v//\\/}"; v="${v//$'\r'/ }"; v="${v//$'\n'/ }"
while [[ $v == *"  "* ]]; do v="${v//  / }"; done                        # Any run of spaces this leaves becomes a single space
printf '%s' "$v"
}

if [[ $(uname) == "Darwin" ]] && perl -MEncode -MUnicode::Normalize -e 1 2>/dev/null; then NFCPERL=1; else NFCPERL=0; fi
function to_nfc {
if [[ $NFCPERL -eq 1 ]]; then
  perl -MEncode -MUnicode::Normalize -e 'local $/; my $in = <STDIN> // ""; my $copy = $in; my $s = eval { Encode::decode("UTF-8", $copy, Encode::FB_CROAK) }; print defined $s ? Encode::encode("UTF-8", NFC($s)) : $in;'
else
  cat
fi
}

# bits_suffix FILE: prints the "-<bit depth>-<sample rate>" suffix for FILE (e.g. "-24-96000"),
# or nothing if FLAC can't report them. grep -a, because metaflac's listing can include binary picture data.
function bits_suffix {
local listing depth rate
listing=$(metaflac --list "$1" 2>/dev/null)
depth=$($GREPPROG -a -m1 "bits-per-sample" <<< "$listing" | awk '{print $2}')
rate=$($GREPPROG -a -m1 "sample_rate" <<< "$listing" | awk '{print $2}')
if [[ -n $depth && -n $rate ]]; then echo "-$depth-$rate"; fi
}

# retarget_cuesheet FILE: if FILE carries an embedded cuesheet, makes its FILE line name FILE as it is now
# called, so the cuesheet always describes the file it lives in (after a SuperFLAC is renamed, for example).
# Files without a cuesheet are left alone.
function retarget_cuesheet {
local f="$1" name tmpcue
metaflac --show-tag=CUESHEET "$f" 2>/dev/null | $GREPPROG -q . || return 0
name="${f##*/}"                                       # Just the file name (BSD basename mishandles "--")
tmpcue="$CONFDIR/tmp/retarget.cue"
metaflac --show-tag=CUESHEET "$f" 2>/dev/null | $SEDPROG '1s/^[Cc][Uu][Ee][Ss][Hh][Ee][Ee][Tt]=//' \
  | awk -v n="$name" '/^FILE "/ { print "FILE \"" n "\" WAVE"; next } { print }' > "$tmpcue"
if [[ -s $tmpcue ]]; then
  metaflac --remove-tag=CUESHEET "$f" 2>/dev/null
  metaflac $UTFCHARS --set-tag-from-file=CUESHEET="$tmpcue" "$f" 2>/dev/null
fi
rm -f "$tmpcue"
}

# is_superflac FILE: true if FILE is a SuperFLAC that Semplice made, ie its embedded cuesheet starts with Semplice's
# own "REM durations:" line. A bought FLAC with its vendor's cuesheet doesn't count. SuperFLACs keep their names when
# tracks are tagged, numbered or renumbered: their tags (TRACKNUMBER included) are still written as normal.
function is_superflac {
metaflac --show-tag=CUESHEET "$1" 2>/dev/null | head -n 1 | $GREPPROG -qi '^cuesheet=REM durations:'
}

# add_bits_to_names: if NAMEBITS is set, adds the bits_suffix to every FLAC name in the current
# folder that doesn't already end with it. Used by track tagging and Quit.
function add_bits_to_names {
local f suffix
if [[ $NAMEBITS -ne 1 ]]; then return; fi
for f in *.flac; do
  [[ -f $f ]] || continue
  suffix=$(bits_suffix "$f")
  if [[ -n $suffix && ${f%.flac} != *"$suffix" ]]; then
    mv -- "$f" "${f%.flac}$suffix.flac"
    retarget_cuesheet "${f%.flac}$suffix.flac"          # A SuperFLAC's embedded cuesheet follows it to its new name
  fi
done
}

# copy_to_clipboard FILE: puts FILE's contents on the clipboard. On macOS, pbcopy is built in and always works.
# On Linux, use wl-copy (Wayland) or xclip (X11) if installed; otherwise fall back to the terminal's own clipboard
# escape sequence (OSC 52), which WezTerm understands.
function copy_to_clipboard
{
if [[ $(uname) == "Darwin" ]]; then
  pbcopy < "$1"
elif [[ -n $WAYLAND_DISPLAY ]] && command -v wl-copy >/dev/null 2>&1; then
  wl-copy < "$1"
elif [[ -n $DISPLAY ]] && command -v xclip >/dev/null 2>&1; then
  xclip -selection clipboard < "$1"
else
  printf '\033]52;c;%s\a' "$(base64 < "$1" | tr -d '\n')" > /dev/tty
fi
}

# warn_corrupt: semclean.sh lists every FLAC whose audio MD5 does not match its stored checksum;
# this shows that list, if there is one. Used by K (all menus) and by Quit.
function warn_corrupt {
local LIST="$CONFDIR/tmp/corruptflacs.txt" FILE MSG
if [[ -s $LIST ]]; then
  FILE=$(head -n 1 "$LIST")                      # Only the first damaged file is named
  if [[ $(find . -maxdepth 1 -type f -name "*.flac" ! -name '._*' | wc -l) -gt 1 ]]; then
    MSG="Corruption has definitely been detected in this file, but it may be present in other FLACs in this folder. Please restore from backup before re-checking the files."
  else
    MSG="Corruption has definitely been detected in this file. Please restore from backup before re-checking the file."
  fi
  dialog --stdout --backtitle "Semplice Tag Cleaning" --title " Possibly Corrupt Files Detected! " --msgbox "\nAt least one of the FLACs in this folder has an MD5 checksum mismatch, indicating internal corruption:\n\n$FILE\n\n$MSG" 14 80
fi
warn_nomd5                                         # Then any FLACs that have no checksum at all
}

# warn_nomd5: semclean.sh lists every FLAC whose stored checksum is all zeros (never recorded). Says so,
# naming the first, and offers to add the checksums by re-encoding those files in place.
function warn_nomd5 {
local LIST="$CONFDIR/tmp/nomd5flacs.txt" FILE
if [[ -s $LIST ]]; then
  FILE=$(head -n 1 "$LIST")
  if dialog --stdout --backtitle "Semplice Tag Cleaning" --title " FLACs Without Checksums Detected! " --yesno "\nAt least one of the FLACs in this folder has no internal checksum, which is regarded as an error:\n\n$FILE\n\nWould you like to add the missing checksums now? Any tags and artwork will be preserved and absolutely no alteration to the music stream data will be made if you answer yes." 14 80; then
    MESSAGE="Adding checksums. Please wait…  "
    add_checksums & spinner $!
  fi
fi
}

# add_checksums: re-encodes each FLAC listed in nomd5flacs.txt to FLAC, which records a fresh checksum, then
# copies its tags and artwork across. A file is replaced only if the new one has a checksum and the same length.
function add_checksums {
local f TMP
while IFS= read -r f; do
  [[ -f $f ]] || continue
  TMP="${f%.flac}.md5fix.tmp"
  rm -f "$TMP"
  if flac --silent -f -8 "$f" -o "$TMP" 2>/dev/null \
     && [[ $(metaflac --show-md5sum "$TMP") != "00000000000000000000000000000000" ]] \
     && [[ $(metaflac --show-total-samples "$TMP") == "$(metaflac --show-total-samples "$f")" ]]; then
    metaflac $UTFCHARS --remove-all-tags "$TMP"
    metaflac $UTFCHARS --export-tags-to=- "$f" | metaflac $UTFCHARS --import-tags-from=- "$TMP"
    metaflac --remove --block-type=PICTURE "$TMP" 2>/dev/null
    if metaflac --export-picture-to="$CONFDIR/tmp/md5fixart" "$f" 2>/dev/null; then
      metaflac --import-picture-from="$CONFDIR/tmp/md5fixart" "$TMP"
      rm -f "$CONFDIR/tmp/md5fixart"
    fi
    mv -f "$TMP" "$f"
  else
    rm -f "$TMP"
  fi
done < "$CONFDIR/tmp/nomd5flacs.txt"
}

# get_tag NAME FILE: prints the value of tag NAME in FILE as a single line. Only the leading
# "NAME=" is removed, so values containing '=' survive intact. Repeated tags and multi-line
# values are joined with single spaces (see flatten_lines). Not for CUESHEET, which must keep
# its line breaks.
function get_tag {
metaflac $UTFCHARS --show-tag="$1" "$2" 2>/dev/null | awk -v pre="$1=" '
  { if (tolower(substr($0, 1, length(pre))) == tolower(pre)) $0 = substr($0, length(pre) + 1); print }' | flatten_lines
}

# refresh_drive_offsets: rebuilds driveoffsets.csv from AccurateRip's own list of drive read offsets,
# DriveOffsets.bin. Each drive is a 69-byte record: its read offset as a little-endian signed 16-bit
# number, then its "VENDOR - MODEL" name in 32 bytes, then 35 unused bytes. The list is written as
# "name|offset" lines, the layout lookup_drive_offset reads. Uses only wget, od and awk. If the
# download or the conversion fails, any existing list is kept as it is.
function refresh_drive_offsets {
local binfile="$CONFDIR/tmp/DriveOffsets.bin" newlist="$CONFDIR/tmp/cddriveoffsets.new"
mkdir -p "$CONFDIR/tmp" "$CONFDIR/txt"
local attempt
for attempt in {1..5}; do                                                     # Up to five tries, each limited to 10 seconds
  wget --quiet --tries=1 --timeout=10 http://www.accuraterip.com/accuraterip/DriveOffsets.bin -O "$binfile" && [[ -s "$binfile" ]] && break
  rm -f "$binfile"; sleep 1
done
if [[ -s "$binfile" ]]; then
  od -A n -t u1 -v "$binfile" | awk '
    { for (i = 1; i <= NF; i++) b[n++] = $i }
    END {
      for (r = 0; r + 69 <= n; r += 69) {
        offset = b[r] + 256 * b[r+1]; if (offset >= 32768) offset -= 65536
        name = ""
        for (i = r + 2; i < r + 34 && b[i] != 0; i++) name = name sprintf("%c", b[i])
        sub(/[ \t]+$/, "", name)
        if (name != "") print name "|" offset
      }
    }' > "$newlist"
  # A real list holds thousands of drives: anything much shorter means the download wasn't the real thing
  if [[ $(wc -l < "$newlist") -gt 100 ]]; then mv "$newlist" "$CONFDIR/txt/driveoffsets.csv"; fi
fi
rm -f "$binfile" "$newlist"
}

# lookup_drive_offset DEVICE: prints the read offset listed in driveoffsets.csv for the drive at
# DEVICE (as identified by cdparanoia), or nothing if the drive is not listed. Linux only.
# driveoffsets.csv is this computer's own copy, refreshed from AccurateRip, and is never committed;
# cddriveoffsets.csv is Semplice's fallback copy in the repository, and is never changed here.
function lookup_drive_offset {
local driveid offsetlist="$CONFDIR/txt/driveoffsets.csv"
# Refresh the list from AccurateRip when it is missing or more than 30 days old (a fresh install
# fetches it too). If AccurateRip can't be reached, the existing list is used as it is.
if [[ ! -f "$offsetlist" || -n $(find "$offsetlist" -mtime +30 2>/dev/null) ]]; then
  refresh_drive_offsets
fi
# Last resort, when AccurateRip couldn't be reached and there is no list at all: Semplice's own copy,
# dated as old so that AccurateRip is tried again at the next lookup
if ! [[ -f "$offsetlist" ]]; then
  if [[ -s "$CONFDIR/txt/cddriveoffsets.csv" ]]; then
    cp "$CONFDIR/txt/cddriveoffsets.csv" "$offsetlist"
  else
    for attempt in {1..5}; do                                                 # Up to five tries; only a non-empty file counts
      wget --quiet --tries=1 https://raw.githubusercontent.com/dizwell/semplice4/main/txt/cddriveoffsets.csv -O "$offsetlist" && [[ -s "$offsetlist" ]] && break
      rm -f "$offsetlist"; sleep 1
    done
  fi
  [[ -s "$offsetlist" ]] && touch -t 200001010000 "$offsetlist" || rm -f "$offsetlist"
fi
driveid=$(cdparanoia -vsQ -d "$1" 2>&1 | awk -F: '/sensed/ {print $2}' | awk '{print $--NF}')
if [[ -z $driveid ]]; then return; fi
$GREPPROG -Rnw "$offsetlist" -e "$driveid" | awk -F '|' '{print $2; exit;}'
}
