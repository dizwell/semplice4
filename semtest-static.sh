#!/usr/bin/env bash
# ====================================================================================================
# semtest-static.sh: static test harness for Semplice, laid out like Giocoso's giotest-static.sh and
# Niente's nentest-static.sh. Static checks only: it never runs Semplice. For now it holds one check:
# that every bundled Linux helper program runs on RHEL 9's glibc.
#
# Usage:  semtest-static.sh [ROOT]
#
# ROOT is the folder holding semplice4.sh, with the helper programs in ROOT/exec. It defaults to
# ~/.local/share/semplice4.
#
# Exit status: 0 if there are no FAILs (WARNs are advisory), 1 otherwise.
# ====================================================================================================
ROOT="${1:-$HOME/.local/share/semplice4}"
ROOT="${ROOT%/}"
FAILS=0; WARNS=0; PASSES=0

if [[ ! -d $ROOT ]]; then echo "No such folder: $ROOT"; exit 2; fi

function heading {
  echo; echo "== $1"
}

function pass {
  PASSES=$((PASSES + 1)); echo "  PASS  $1"
}

function warn {
  WARNS=$((WARNS + 1)); echo "  WARN  $1"
  shift; for line in "$@"; do echo "          $line"; done
}

function fail {
  FAILS=$((FAILS + 1)); echo "  FAIL  $1"
  shift; for line in "$@"; do echo "          $line"; done
}

# ----------------------------------------------------------------------------------------------------
# Glibc floor (G20/SR96/N3): every bundled Linux helper program must run on RHEL 9, whose glibc is 2.34.
# A program built on a newer system demands a newer glibc and fails there, so any program needing more
# than 2.34 is a FAIL. Fully static programs need no glibc at all and pass.
# ----------------------------------------------------------------------------------------------------
GLIBCFLOOR="2.34"
function check_glibc {
  heading "1. Bundled Linux programs need glibc $GLIBCFLOOR at most (RHEL 9)"
  local f need tool="" bad=()
  if command -v readelf >/dev/null 2>&1; then tool=readelf
  elif command -v objdump >/dev/null 2>&1; then tool=objdump
  fi
  if [[ -z $tool ]]; then warn "cannot check: neither readelf nor objdump is installed"; return; fi
  local found=0
  for f in "$ROOT"/exec/*-linux-*; do
    [[ -f $f ]] || continue
    found=1
    if [[ $tool == readelf ]]; then
      need=$(readelf -V "$f" 2>/dev/null | grep -o 'GLIBC_[0-9][0-9.]*' | sed 's/GLIBC_//' | sort -uV | tail -1)
    else
      need=$(objdump -T "$f" 2>/dev/null | grep -o 'GLIBC_[0-9][0-9.]*' | sed 's/GLIBC_//' | sort -uV | tail -1)
    fi
    [[ -z $need ]] && continue                                         # Fully static: needs no glibc
    if [[ $(printf '%s\n%s\n' "$need" "$GLIBCFLOOR" | sort -V | tail -1) != "$GLIBCFLOOR" ]]; then
      bad+=("exec/${f##*/} needs glibc $need")
    fi
  done
  if [[ $found -eq 0 ]]; then warn "no Linux programs found in $ROOT/exec"; return; fi
  if [[ ${#bad[@]} -eq 0 ]]; then pass "every bundled Linux program runs on glibc $GLIBCFLOOR or is fully static"; else fail "bundled Linux programs need a newer glibc than RHEL 9's $GLIBCFLOOR" "${bad[@]}"; fi
}

# ----------------------------------------------------------------------------------------------------
echo "Semplice static checks"
echo "Root: $ROOT"
check_glibc
echo
echo "Result: $PASSES passed, $WARNS warning(s), $FAILS failure(s)"
[[ $FAILS -eq 0 ]]
