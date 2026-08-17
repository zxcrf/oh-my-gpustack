#!/usr/bin/env bash
# common.sh — shared output helpers and check-result bookkeeping.
# Deliberately bash 3.2 compatible (macOS ships bash 3.2): no associative
# arrays, no ${var^^}, no `mapfile`.

# Colors are opt-out via NO_COLOR and auto-disabled when stdout is not a tty.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_CYAN=$'\033[36m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''
  C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_CYAN=''
fi

# Tallies filled in by pass/warn/fail. `omg doctor` exits on these.
OMG_PASS=0
OMG_WARN=0
OMG_FAIL=0
# Newline-separated "level<TAB>title<TAB>hint" records, replayed in the summary.
OMG_FINDINGS=''

section() {
  printf '\n%s%s%s\n' "$C_BOLD$C_BLUE" "── $1 " "$C_RESET"
}

# pass/warn/fail <title> [hint]
pass() {
  OMG_PASS=$((OMG_PASS + 1))
  printf '  %s✔%s %s\n' "$C_GREEN" "$C_RESET" "$1"
  [ -n "${2:-}" ] && printf '      %s%s%s\n' "$C_DIM" "$2" "$C_RESET"
  return 0
}

warn() {
  OMG_WARN=$((OMG_WARN + 1))
  printf '  %s▲%s %s\n' "$C_YELLOW" "$C_RESET" "$1"
  [ -n "${2:-}" ] && printf '      %s%s%s\n' "$C_DIM" "$2" "$C_RESET"
  OMG_FINDINGS="${OMG_FINDINGS}warn	$1	${2:-}
"
  return 0
}

fail() {
  OMG_FAIL=$((OMG_FAIL + 1))
  printf '  %s✘%s %s\n' "$C_RED" "$C_RESET" "$1"
  [ -n "${2:-}" ] && printf '      %s%s%s\n' "$C_DIM" "$2" "$C_RESET"
  OMG_FINDINGS="${OMG_FINDINGS}fail	$1	${2:-}
"
  return 0
}

info() { printf '  %s·%s %s\n' "$C_CYAN" "$C_RESET" "$1"; }
note() { printf '      %s%s%s\n' "$C_DIM" "$1" "$C_RESET"; }

die() {
  printf '%serror:%s %s\n' "$C_RED$C_BOLD" "$C_RESET" "$1" >&2
  exit "${2:-1}"
}

have() { command -v "$1" >/dev/null 2>&1; }

# Compare dotted versions: vercmp_ge 570.86.15 570 -> 0 (true)
# Compares field by field, numerically, ignoring any non-numeric suffix.
vercmp_ge() {
  local have_v="$1" want_v="$2" i
  local -a h w
  IFS='.' read -r -a h <<<"$(printf '%s' "$have_v" | tr -cd '0-9.')"
  IFS='.' read -r -a w <<<"$(printf '%s' "$want_v" | tr -cd '0-9.')"
  for i in 0 1 2; do
    local hv="${h[$i]:-0}" wv="${w[$i]:-0}"
    hv=$((10#${hv:-0})); wv=$((10#${wv:-0}))
    [ "$hv" -gt "$wv" ] && return 0
    [ "$hv" -lt "$wv" ] && return 1
  done
  return 0
}

# summary — prints the tally and returns 1 if anything hard-failed.
summary() {
  printf '\n%s%s%s\n' "$C_BOLD" "── summary " "$C_RESET"
  printf '  %s%d passed%s   %s%d warnings%s   %s%d blocking%s\n' \
    "$C_GREEN" "$OMG_PASS" "$C_RESET" \
    "$C_YELLOW" "$OMG_WARN" "$C_RESET" \
    "$C_RED" "$OMG_FAIL" "$C_RESET"

  if [ "$OMG_FAIL" -gt 0 ]; then
    printf '\n  %sBlocking issues must be resolved before GPUStack will run.%s\n' "$C_RED" "$C_RESET"
    printf '  %sSee docs/troubleshooting.md%s\n' "$C_DIM" "$C_RESET"
    return 1
  fi
  if [ "$OMG_WARN" -gt 0 ]; then
    printf '\n  %sNo blockers. Review the warnings above before going to production.%s\n' "$C_YELLOW" "$C_RESET"
  else
    printf '\n  %sAll checks passed.%s\n' "$C_GREEN" "$C_RESET"
  fi
  return 0
}
