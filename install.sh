#!/bin/sh
# Installs the Chainabit CLI for the current user on macOS or Linux. No sudo needed.
#
#   curl -fsSL https://raw.githubusercontent.com/Chainabit/cli/main/install.sh | sh
#
# With options (note the "-s --"):
#   curl -fsSL https://raw.githubusercontent.com/Chainabit/cli/main/install.sh | sh -s -- --version 2.4.8
#
# What it does, all inside your home folder:
#   1. checks the operating system, that you are not root, and that Node.js 20 or newer and npm exist;
#   2. installs @chainabit/cli with npm into  ${XDG_DATA_HOME:-~/.local/share}/chainabit/cli;
#   3. writes two small launchers, chainabit and cb, into ~/.local/bin;
#   4. runs `chainabit --version` to prove it works;
#   5. tells you if another `chainabit` earlier on your PATH would run instead of this one.
# It never uses sudo, never edits your shell startup files and never touches ~/.chainabit (your login).
#
# Options:
#   --version <v>    npm version or dist-tag to install (default: latest)
#   --package <spec> a full npm package spec or a path to a .tgz, instead of @chainabit/cli@<version>
#   --root <dir>     where the CLI lives (default: ${XDG_DATA_HOME:-~/.local/share}/chainabit)
#   --bin-dir <dir>  where the launchers go (default: ~/.local/bin)
#   --uninstall      remove the CLI and its launchers (your login in ~/.chainabit is kept)
#   --help           show this text

set -eu

MIN_NODE_MAJOR=20
MARKER='# chainabit-installer launcher'

VERSION=latest
PACKAGE=
ROOT=
BIN_DIR=
UNINSTALL=0

say() { printf '%s\n' "$*"; }
stop() {
  printf '\nChainabit installer: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,24p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' || true
}

while [ $# -gt 0 ]; do
  case "$1" in
    --version) [ $# -ge 2 ] || stop '--version needs a value.'; VERSION=$2; shift 2 ;;
    --package) [ $# -ge 2 ] || stop '--package needs a value.'; PACKAGE=$2; shift 2 ;;
    --root) [ $# -ge 2 ] || stop '--root needs a folder.'; ROOT=$2; shift 2 ;;
    --bin-dir) [ $# -ge 2 ] || stop '--bin-dir needs a folder.'; BIN_DIR=$2; shift 2 ;;
    --uninstall) UNINSTALL=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) stop "Unknown option: $1 (see --help)." ;;
  esac
done

# --- this computer --------------------------------------------------------------------------

case "$(uname -s 2>/dev/null)" in
  Darwin|Linux) ;;
  *) stop 'This installer is for macOS and Linux. On Windows use install.ps1 (see https://github.com/Chainabit/cli#installation).' ;;
esac

# A root install leaves root-owned files that your normal account cannot run or update.
if [ "$(id -u)" = "0" ]; then
  stop 'Do not run this as root or with sudo: it installs for one user, and root-owned files would stop that user from running or updating the CLI. Open a normal terminal as the user who will use Chainabit and run it again.'
fi

[ -n "${HOME:-}" ] && [ -d "$HOME" ] || stop 'Your home folder (HOME) is not set, so there is nowhere to install.'

[ -n "$ROOT" ] || ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/chainabit"
[ -n "$BIN_DIR" ] || BIN_DIR="$HOME/.local/bin"
CLI_DIR="$ROOT/cli"

# --- uninstall ------------------------------------------------------------------------------

if [ "$UNINSTALL" = "1" ]; then
  for name in chainabit cb; do
    f="$BIN_DIR/$name"
    # Only remove a launcher this installer wrote; never someone else's file of the same name.
    if [ -f "$f" ] && grep -q "$MARKER" "$f" 2>/dev/null; then rm -f "$f"; fi
  done
  [ -d "$CLI_DIR" ] && rm -rf "$CLI_DIR"
  rmdir "$ROOT" 2>/dev/null || true
  say 'Chainabit CLI removed.'
  say 'Your login and settings in ~/.chainabit were kept.'
  exit 0
fi

# --- node and npm ---------------------------------------------------------------------------

NODE=$(command -v node 2>/dev/null || true)
[ -n "$NODE" ] || stop "Node.js was not found. Install Node.js $MIN_NODE_MAJOR or newer (LTS) from https://nodejs.org (or with your package manager or nvm), open a new terminal and run this installer again."

NODE_VERSION=$("$NODE" -p 'process.versions.node' 2>/dev/null || true)
NODE_MAJOR=${NODE_VERSION%%.*}
case "$NODE_MAJOR" in
  ''|*[!0-9]*) stop "Could not read the version of $NODE. Reinstall Node.js $MIN_NODE_MAJOR or newer from https://nodejs.org." ;;
esac
if [ "$NODE_MAJOR" -lt "$MIN_NODE_MAJOR" ]; then
  stop "Node.js $NODE_VERSION is too old: the Chainabit CLI needs Node.js $MIN_NODE_MAJOR or newer. Install the current LTS from https://nodejs.org (or with nvm: nvm install --lts), open a new terminal and run this installer again."
fi

NPM="$(dirname "$NODE")/npm"
[ -x "$NPM" ] || NPM=$(command -v npm 2>/dev/null || true)
[ -n "$NPM" ] || stop 'npm was not found next to Node.js. Reinstall Node.js from https://nodejs.org (it includes npm), then run this installer again.'

say 'Checking this computer...'
say "  $(uname -s) $(uname -m), Node.js $NODE_VERSION"

# --- install --------------------------------------------------------------------------------

mkdir -p "$CLI_DIR" "$BIN_DIR" || stop "Could not create $CLI_DIR and $BIN_DIR. Check that you may write in your home folder."
[ -f "$CLI_DIR/package.json" ] || printf '%s\n' '{"name":"chainabit-install","private":true}' > "$CLI_DIR/package.json"

SPEC=$PACKAGE
[ -n "$SPEC" ] || SPEC="@chainabit/cli@$VERSION"
say "Installing $SPEC ..."
LOG=$(mktemp "${TMPDIR:-/tmp}/chainabit-install.XXXXXX")
trap 'rm -f "$LOG"' EXIT
if ! "$NPM" install "$SPEC" --prefix "$CLI_DIR" --no-fund --no-audit --no-package-lock --ignore-scripts --loglevel error >"$LOG" 2>&1; then
  stop "npm could not install the CLI. Details:
$(cat "$LOG")
Check your internet connection and any proxy or registry settings in your .npmrc, then run this installer again."
fi

PKG_DIR="$CLI_DIR/node_modules/@chainabit/cli"
[ -f "$PKG_DIR/package.json" ] || stop 'The installed package is missing. Please report this at https://github.com/Chainabit/cli/issues'
BIN_REL=$("$NODE" -e '
  const m = require(process.argv[1]);
  const b = typeof m.bin === "string" ? m.bin : (m.bin && m.bin.chainabit);
  if (b) process.stdout.write(b.replace(/^\.\//, ""));
' "$PKG_DIR/package.json" 2>/dev/null || true)
[ -n "$BIN_REL" ] || stop 'The installed package has no chainabit entry point. Please report this at https://github.com/Chainabit/cli/issues'
ENTRY="$PKG_DIR/$BIN_REL"
[ -f "$ENTRY" ] || stop "The installed package has no file at $ENTRY. Please report this at https://github.com/Chainabit/cli/issues"

# The launcher looks up node when it runs, so switching Node versions (nvm, brew) keeps working.
for name in chainabit cb; do
  f="$BIN_DIR/$name"
  if [ -e "$f" ] && ! grep -q "$MARKER" "$f" 2>/dev/null; then
    stop "$f already exists and was not written by this installer, so it was left alone. Move or remove it, then run this installer again."
  fi
  {
    printf '#!/bin/sh\n%s\n' "$MARKER"
    printf 'command -v node >/dev/null 2>&1 || { echo "chainabit: Node.js %s or newer was not found on PATH. Install it from https://nodejs.org" >&2; exit 127; }\n' "$MIN_NODE_MAJOR"
    printf 'exec node %s "$@"\n' "'$ENTRY'"
  } > "$f"
  chmod 755 "$f"
done

# --- prove it works -------------------------------------------------------------------------

SHOWN=$("$BIN_DIR/chainabit" --version 2>&1) || stop "Installed, but \`chainabit --version\` failed:
$SHOWN
Run \"$BIN_DIR/chainabit\" doctor and send the output to support."
SHOWN=$(printf '%s\n' "$SHOWN" | tail -n 1)

say ''
say "Chainabit CLI $SHOWN is installed."
say "  Launchers: $BIN_DIR/chainabit and $BIN_DIR/cb"

# --- will a terminal actually run this one? -------------------------------------------------

ON_PATH=0
case ":$PATH:" in *":$BIN_DIR:"*) ON_PATH=1 ;; esac

FIRST=$(command -v chainabit 2>/dev/null || true)
if [ "$ON_PATH" = "0" ]; then
  say ''
  say "$BIN_DIR is not on your PATH yet. Add this line to your shell startup file (~/.profile, ~/.bashrc or ~/.zshrc), then open a new terminal:"
  say "  export PATH=\"$BIN_DIR:\$PATH\""
elif [ -n "$FIRST" ] && [ "$FIRST" != "$BIN_DIR/chainabit" ]; then
  say ''
  say "Another chainabit comes first on your PATH and will run instead of this one: $FIRST"
  if ! "$FIRST" --version >/dev/null 2>&1; then
    say '  It does not start on this account, so typing chainabit will fail until it is removed.'
  fi
  say "  Remove or rename it (it may need sudo), or put $BIN_DIR before $(dirname "$FIRST") in your PATH."
fi

say ''
say 'Next: chainabit auth login    (and chainabit doctor if anything is off)'
