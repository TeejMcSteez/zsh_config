#!/usr/bin/env bash
set -euo pipefail

command -v git >/dev/null || { echo "git not installed" >&2; exit 1; }
command -v zsh >/dev/null || { echo "zsh not installed" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
SRC_ZSHRC="$SCRIPT_DIR/zshrc"
ZSH_DIR="$HOME/.zsh"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"

[[ -f "$SRC_ZSHRC" ]] || { echo "missing $SRC_ZSHRC" >&2; exit 1; }
# If ~/.zshrc is a symlink to the repo's zshrc, rewriting it would corrupt the source.
if [[ -e "$ZSHRC" && "$(readlink -f "$ZSHRC")" == "$(readlink -f "$SRC_ZSHRC")" ]]; then
  echo "$ZSHRC points at $SRC_ZSHRC; remove the symlink first" >&2; exit 1
fi

mkdir -p "$ZSH_DIR"
touch "$ZSHRC"

clone() {  # clone <url> <dest>; skip if present
  if [[ -d "$2/.git" ]]; then
    git -C "$2" pull --ff-only
  else
    git clone --depth 1 "$1" "$2"
  fi
}

clone https://github.com/zsh-users/zsh-autosuggestions.git     "$ZSH_DIR/zsh-autosuggestions"
clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_DIR/zsh-syntax-highlighting"

BEGIN_MARK='# >>> zsh_config >>>'
END_MARK='# <<< zsh_config <<<'
AUTOSUGGEST_LINE="source $ZSH_DIR/zsh-autosuggestions/zsh-autosuggestions.zsh"
HIGHLIGHT_LINE="source $ZSH_DIR/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# Remove previous managed block (so reruns pick up zshrc edits) and any
# plugin lines left over from older versions of this script.
tmp="$(mktemp)"
awk -v b="$BEGIN_MARK" -v e="$END_MARK" \
    -v l1='autoload -Uz compinit && compinit' -v l2="$AUTOSUGGEST_LINE" -v l3="$HIGHLIGHT_LINE" '
  $0 == b { skip = 1; next }
  $0 == e { skip = 0; next }
  skip { next }
  $0 == l1 || $0 == l2 || $0 == l3 || $0 == "# syntax-highlighting must be sourced last" { next }
  { print }
' "$ZSHRC" > "$tmp"
cat "$tmp" > "$ZSHRC"
rm -f "$tmp"

{
  echo "$BEGIN_MARK"
  # Point compinstall at this machine's .zshrc, whatever path the source has.
  awk -v z="$ZSHRC" '
    /^zstyle :compinstall filename / { print "zstyle :compinstall filename '\''" z "'\''"; next }
    { print }
  ' "$SRC_ZSHRC"
  echo "$AUTOSUGGEST_LINE"
  # syntax-highlighting must be sourced last
  echo "$HIGHLIGHT_LINE"
  echo "$END_MARK"
} >> "$ZSHRC"

echo "zsh environment setup complete. Run: exec zsh"
