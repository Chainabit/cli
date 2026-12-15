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
#   5. makes new terminals run this one first: when another `chainabit` earlier on your PATH would win
#      (or ~/.local/bin is not on your PATH), it adds one marked block to your shell startup file
#      (~/.profile, ~/.bashrc or ~/.zshrc) that puts ~/.local/bin at the start of PATH.
# It never uses sudo and never touches ~/.chainabit (your login). --uninstall removes the block again.
#
# Options:
#   --version <v>    npm version or dist-tag to install (default: latest)
#   --package <spec> a full npm package spec or a path to a .tgz, instead of @chainabit/cli@<version>
#   --root <dir>     where the CLI lives (default: ${XDG_DATA_HOME:-~/.local/share}/chainabit)
#   --bin-dir <dir>  where the launchers go (default: ~/.local/bin)
#   --no-modify-path do not edit any shell startup file (you then manage your PATH yourself)
#   --uninstall      remove the CLI, its launchers and its PATH block (your login in ~/.chainabit is kept)
#   --help           show this text

set -eu

MIN_NODE_MAJOR=20
MARKER='# chainabit-installer launcher'

VERSION=latest
PACKAGE=
ROOT=
BIN_DIR=
UNINSTALL=0
MODIFY_PATH=1
PATH_BEGIN='# >>> chainabit >>>'
PATH_END='# <<< chainabit <<<'

say() { printf '%s\n' "$*"; }
stop() {
  printf '\nChainabit installer: %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '2,30p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' || true
}

while [ $# -gt 0 ]; do
  case "$1" in
    --version) [ $# -ge 2 ] || stop '--version needs a value.'; VERSION=$2; shift 2 ;;
    --package) [ $# -ge 2 ] || stop '--package needs a value.'; PACKAGE=$2; shift 2 ;;
    --root) [ $# -ge 2 ] || stop '--root needs a folder.'; ROOT=$2; shift 2 ;;
    --bin-dir) [ $# -ge 2 ] || stop '--bin-dir needs a folder.'; BIN_DIR=$2; shift 2 ;;
    --no-modify-path) MODIFY_PATH=0; shift ;;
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

# Shell startup files that get the PATH block, by the user's login shell. Existing files only, except
# the main one, which is created when none of them exists.
path_files() {
  case "$(basename "${SHELL:-sh}")" in
    zsh)  set -- "$HOME/.zshrc" "$HOME/.zprofile" ;;
    bash) set -- "$HOME/.bashrc" "$HOME/.profile" "$HOME/.bash_profile" ;;
    *)    set -- "$HOME/.profile" ;;
  esac
  for f in "$@"; do [ -f "$f" ] && printf '%s\n' "$f"; done
  return 0
}
path_main_file() {
  case "$(basename "${SHELL:-sh}")" in
    zsh) printf '%s\n' "$HOME/.zshrc" ;;
    *)   printf '%s\n' "$HOME/.profile" ;;
  esac
}

# Removes a block this installer wrote, keeping every other line exactly as it was.
strip_path_block() {
  f=$1
  grep -q "$PATH_BEGIN" "$f" 2>/dev/null || return 0
  tmp=$(mktemp "${TMPDIR:-/tmp}/chainabit-rc.XXXXXX")
  # Drops the block and the one blank line the installer put before it; every other line is kept.
  awk -v b="$PATH_BEGIN" -v e="$PATH_END" '
    $0==b { skip=1; if (n>0) n--; next }
    $0==e { skip=0; next }
    skip  { next }
    $0=="" { n++; next }
    { while (n>0) { print ""; n-- } print }
    END { while (n>0) { print ""; n-- } }
  ' "$f" > "$tmp" && cat "$tmp" > "$f"
  rm -f "$tmp"
}

# --- uninstall ------------------------------------------------------------------------------

if [ "$UNINSTALL" = "1" ]; then
  for name in chainabit cb; do
    f="$BIN_DIR/$name"
    # Only remove a launcher this installer wrote; never someone else's file of the same name.
    if [ -f "$f" ] && grep -q "$MARKER" "$f" 2>/dev/null; then rm -f "$f"; fi
  done
  for f in "$HOME/.profile" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc" "$HOME/.zprofile"; do
    [ -f "$f" ] && strip_path_block "$f"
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

# The launcher runs the node on PATH when that is Node.js 20 or newer (so switching versions with nvm or brew
# keeps working) and otherwise the node this installer ran with, so a terminal whose PATH starts with an older
# system Node.js still starts the CLI.
for name in chainabit cb; do
  f="$BIN_DIR/$name"
  if [ -e "$f" ] && ! grep -q "$MARKER" "$f" 2>/dev/null; then
    stop "$f already exists and was not written by this installer, so it was left alone. Move or remove it, then run this installer again."
  fi
  {
    printf '#!/bin/sh\n%s\n' "$MARKER"
    printf 'n=$(command -v node 2>/dev/null || true)\n'
    printf 'v=0\n'
    printf 'if [ -n "$n" ]; then v=$("$n" --version 2>/dev/null); v=${v#v}; v=${v%%%%.*}; fi\n'
    printf 'case "$v" in ""|*[!0-9]*) v=0 ;; esac\n'
    printf 'if [ "$v" -lt %s ]; then n=%s; fi\n' "$MIN_NODE_MAJOR" "'$NODE'"
    printf '[ -x "$n" ] || { echo "chainabit: Node.js %s or newer was not found. Install it from https://nodejs.org" >&2; exit 127; }\n' "$MIN_NODE_MAJOR"
    printf 'exec "$n" %s "$@"\n' "'$ENTRY'"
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

FIRST=$(command -v chainabit 2>/dev/null || true)
OURS="$BIN_DIR/chainabit"
if [ "$FIRST" = "$OURS" ]; then
  : # a terminal opened now already runs this one
elif [ "$MODIFY_PATH" = "1" ]; then
  LINE="case \"\$PATH\" in \"$BIN_DIR\":*) ;; *) export PATH=\"$BIN_DIR:\$PATH\" ;; esac"
  WROTE=
  for f in $(path_files); do
    grep -q "$PATH_BEGIN" "$f" 2>/dev/null && { WROTE="$WROTE $f"; continue; }
    printf '\n%s\n%s\n%s\n' "$PATH_BEGIN" "$LINE" "$PATH_END" >> "$f" && WROTE="$WROTE $f"
  done
  if [ -z "$WROTE" ]; then
    f=$(path_main_file)
    printf '%s\n%s\n%s\n' "$PATH_BEGIN" "$LINE" "$PATH_END" >> "$f" && WROTE=" $f"
  fi
  say ''
  say "Added $BIN_DIR to the start of your PATH in:$WROTE"
  say 'Open a new terminal window (or run: . ~/.profile) so that typing chainabit runs this one.'
  if [ -n "$FIRST" ]; then
    say "Until then, this window still runs: $FIRST"
    "$FIRST" --version >/dev/null 2>&1 || say '  (it does not start on this account, so use a new terminal.)'
  fi
else
  say ''
  if [ -n "$FIRST" ]; then
    say "Another chainabit comes first on your PATH and will run instead of this one: $FIRST"
    "$FIRST" --version >/dev/null 2>&1 || say '  It does not start on this account, so typing chainabit will fail until it is removed.'
  else
    say "$BIN_DIR is not on your PATH."
  fi
  say "Put it first by adding this line to your shell startup file: export PATH=\"$BIN_DIR:\$PATH\""
fi

say ''
say 'Next: chainabit auth login    (and chainabit doctor if anything is off)'
