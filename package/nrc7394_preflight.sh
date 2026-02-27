#!/usr/bin/env bash
# nrc7394_preflight.sh
# Pre-flight validation for Newracom NRC7394 SDK build environment (WSL/Ubuntu)

set -euo pipefail

# ---- helpers ----
ok()   { printf "\033[32m[OK]\033[0m %s\n" "$*"; }
warn() { printf "\033[33m[WARN]\033[0m %s\n" "$*"; }
fail() { printf "\033[31m[FAIL]\033[0m %s\n" "$*"; exit 1; }

need_cmd() {
  local c="$1"
  command -v "$c" >/dev/null 2>&1 || fail "Missing command: $c"
}

# ---- start ----
echo "=== NRC7394 Pre-flight Check ==="
echo "Host: $(uname -a)"
echo "PWD : $(pwd)"
echo

# 1) Basic tools
echo "-- Checking base tools --"
for c in bash git make gcc g++ python3; do need_cmd "$c"; done
ok "Base tools present (bash, git, make, gcc/g++, python3)"

# 2) ARM toolchain
echo
echo "-- Checking ARM GCC toolchain (arm-none-eabi-gcc) --"
if command -v arm-none-eabi-gcc >/dev/null 2>&1; then
  ok "arm-none-eabi-gcc found: $(command -v arm-none-eabi-gcc)"
  arm-none-eabi-gcc --version | head -n 1
else
  fail "arm-none-eabi-gcc not found. Ensure ARM GNU toolchain is installed and PATH is set."
fi

# 3) Confirm we are inside a Git repo
echo
echo "-- Checking Git repository --"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || fail "Not inside a Git repository."
ok "Inside a Git repository"

# 4) Confirm origin
echo
echo "-- Checking remote origin --"
origin_url="$(git remote get-url origin 2>/dev/null || true)"
if [[ -z "$origin_url" ]]; then
  warn "No 'origin' remote configured."
else
  echo "origin: $origin_url"
  if [[ "$origin_url" == *"github.com/newracom/nrc7394_sdk.git"* ]]; then
    ok "Origin matches Newracom NRC7394 SDK GitHub repo"
  else
    warn "Origin is not Newracom GitHub repo (may be fork/internal mirror) — OK if intended."
  fi
fi

# 5) Check expected SDK structure (heuristic)
echo
echo "-- Checking expected SDK folder structure --"
# Heuristic: your repo root is .../nrc7394_sdk/package, containing sdk/, lib/, make/, tools/, etc.
req_paths=( "sdk" "lib" "make" "tools" )
missing=0
for p in "${req_paths[@]}"; do
  if [[ -d "$p" ]]; then
    ok "Found directory: $p/"
  else
    warn "Missing directory: $p/ (are you in nrc7394_sdk/package ?)"
    missing=$((missing+1))
  fi
done
if [[ $missing -ge 2 ]]; then
  warn "Multiple expected directories missing. Consider: cd ~/nrc7394_sdk/package"
fi

# 6) Check Makefile
echo
echo "-- Checking Makefile --"
[[ -f "Makefile" ]] && ok "Makefile present" || fail "Makefile missing in current directory."

# 7) Optional: check build selection marker (often created by make select)
echo
echo "-- Checking build selection state --"
if [[ -f ".build-target" ]]; then
  ok ".build-target present (a build target has been selected before)"
else
  warn ".build-target not present (run 'make select ...' before building if required)"
fi

# 8) Check ignore hygiene (optional)
echo
echo "-- Checking .gitignore (recommended entries) --"
if [[ -f ".gitignore" ]]; then
  ok ".gitignore present"
  grep -qE '^\s*\.vscode/\s*$' .gitignore && ok ".gitignore ignores .vscode/" || warn ".gitignore does not ignore .vscode/ (optional)"
  grep -qE '^\s*out/\s*$' .gitignore     && ok ".gitignore ignores out/"     || warn ".gitignore does not ignore out/ (recommended)"
  grep -qE '^\s*\.build-target\s*$' .gitignore && ok ".gitignore ignores .build-target" || warn ".gitignore does not ignore .build-target (recommended)"
else
  warn ".gitignore missing (recommended to add ignores for out/, .vscode/, .build-target)"
fi

# 9) Git identity
echo
echo "-- Checking Git user identity --"
name="$(git config user.name || true)"
email="$(git config user.email || true)"
gname="$(git config --global user.name || true)"
gemail="$(git config --global user.email || true)"

# Prefer repo-local identity if set, else global
use_name="${name:-$gname}"
use_email="${email:-$gemail}"

if [[ -z "$use_name" || -z "$use_email" ]]; then
  warn "Git user identity not fully set. Commits may fail."
  echo "  Suggested:"
  echo "    git config --global user.name  \"Your Name\""
  echo "    git config --global user.email \"you@example.com\""
else
  ok "Git identity set: $use_name <$use_email>"
fi

# 10) Optional: check serial devices (useful if flashing/logging)
echo
echo "-- Checking serial devices (optional) --"
tty_candidates=(/dev/ttyUSB* /dev/ttyACM*)
found_any=0
for t in "${tty_candidates[@]}"; do
  if compgen -G "$t" >/dev/null; then
    echo "  Found: $t"
    found_any=1
  fi
done
if [[ $found_any -eq 1 ]]; then
  ok "Serial device(s) detected"
else
  warn "No /dev/ttyUSB* or /dev/ttyACM* detected (OK if not attached or using usbipd later)"
fi

# 11) Dry-run build check (non-destructive)
# We avoid running 'make -j' automatically because it can take time and depends on selection.
echo
echo "-- Checking make invocation --"
make --version | head -n 1 >/dev/null 2>&1 && ok "make is runnable"
ok "Pre-flight checks completed"

echo
echo "Next steps (typical):"
echo "  make select target=nrc7394.sdk.release APP_NAME=sample_tcp_client"
echo "  make -j"
