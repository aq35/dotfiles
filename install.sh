#!/usr/bin/env bash
# =============================================================================
# install.sh — dotfiles を展開する（何度実行しても安全）
#   ./install.sh                 リンク作成 + rc 追記
#   ./install.sh --with-tools    + fzf / zoxide / eza / bat / ripgrep を導入
#   ./install.sh --no-restart    最後にシェルを再起動しない
# =============================================================================
set -eu

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y%m%d-%H%M%S)"
MARK_BEGIN="# >>> dotfiles >>>"
MARK_END="# <<< dotfiles <<<"
WITH_TOOLS=0; RESTART=1

for a in "$@"; do
  case "$a" in
    --with-tools) WITH_TOOLS=1 ;;
    --no-restart) RESTART=0 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 1 ;;
  esac
done

if [ -t 1 ]; then G=$'\033[32m'; Y=$'\033[33m'; C=$'\033[36m'; Z=$'\033[0m'; else G=; Y=; C=; Z=; fi
info() { printf '%s==>%s %s\n' "$C" "$Z" "$*"; }
ok()   { printf '%s ✓%s %s\n' "$G" "$Z" "$*"; }
warn() { printf '%s !%s %s\n' "$Y" "$Z" "$*"; }

# --- シンボリックリンク（既存ファイルはバックアップ） ---
link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    ok "already linked: $dst"; return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$BACKUP_DIR"
    mv "$dst" "$BACKUP_DIR/"
    warn "backup: $dst -> $BACKUP_DIR/"
  fi
  ln -s "$src" "$dst"
  ok "linked: $dst -> $src"
}

# --- 既存 ~/.gitconfig の user 情報を ~/.gitconfig.local へ引き継ぐ ---
seed_gitconfig_local() {
  local local_cfg="$HOME/.gitconfig.local" cur="$HOME/.gitconfig" n e
  [ -e "$local_cfg" ] && return
  if [ -f "$cur" ] && [ ! -L "$cur" ]; then
    n=$(git config -f "$cur" --get user.name 2>/dev/null || true)
    e=$(git config -f "$cur" --get user.email 2>/dev/null || true)
  else
    n=""; e=""
  fi
  if [ -n "$n$e" ]; then
    : > "$local_cfg"
    [ -n "$n" ] && git config -f "$local_cfg" user.name "$n"
    [ -n "$e" ] && git config -f "$local_cfg" user.email "$e"
    ok "created ~/.gitconfig.local (既存の user 情報を引き継ぎ)"
  else
    printf '# 個人設定をここに書く\n# [user]\n#\tname = Your Name\n#\temail = you@example.com\n' > "$local_cfg"
    warn "~/.gitconfig.local を作成しました。user.name / user.email を設定してください"
  fi
}

# --- rc ファイルへ読み込みブロックを追記（既存ブロックは置換 = 冪等） ---
inject_rc() {
  local rc="$1" tmp
  [ -e "$rc" ] || touch "$rc"
  tmp="$(mktemp)"
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    $0==b {skip=1; next}
    $0==e {skip=0; next}
    !skip {print}' "$rc" > "$tmp"
  {
    cat "$tmp"
    printf '%s\n' "$MARK_BEGIN"
    printf 'export DOTFILES_DIR="%s"\n' "$DOTFILES_DIR"
    printf '[ -f "$HOME/.aliases.sh" ] && . "$HOME/.aliases.sh"\n'
    printf '%s\n' "$MARK_END"
  } > "$rc"
  rm -f "$tmp"
  ok "updated: $rc"
}

# --- 任意: 定番ツールの導入（失敗しても続行） ---
install_tools() {
  local pkgs="fzf zoxide eza bat ripgrep" p
  if command -v brew >/dev/null 2>&1; then
    info "Homebrew で導入: $pkgs"
    for p in $pkgs; do brew list "$p" >/dev/null 2>&1 || brew install "$p" || warn "skip $p"; done
  elif command -v apt-get >/dev/null 2>&1; then
    info "apt で導入: $pkgs"
    local SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
    $SUDO apt-get update -qq || warn "apt update failed"
    for p in $pkgs; do
      dpkg -s "$p" >/dev/null 2>&1 || $SUDO apt-get install -y -qq "$p" || warn "skip $p (このUbuntuには無いかも)"
    done
  else
    warn "brew / apt-get が見つかりません。ツール導入をスキップ"
  fi
}

info "dotfiles: $DOTFILES_DIR"
seed_gitconfig_local
link "$DOTFILES_DIR/aliases.sh" "$HOME/.aliases.sh"
link "$DOTFILES_DIR/.gitconfig" "$HOME/.gitconfig"

# 存在する rc に追記。どちらも無ければ $SHELL に合わせて作成
did=0
[ -f "$HOME/.bashrc" ] && { inject_rc "$HOME/.bashrc"; did=1; }
[ -f "$HOME/.zshrc" ]  && { inject_rc "$HOME/.zshrc";  did=1; }
if [ "$did" -eq 0 ]; then
  case "${SHELL:-}" in *zsh) inject_rc "$HOME/.zshrc" ;; *) inject_rc "$HOME/.bashrc" ;; esac
fi

[ "$WITH_TOOLS" -eq 1 ] && install_tools

printf '\n%s🎉 dotfiles のセットアップが完了しました%s\n' "$G" "$Z"
if [ "$RESTART" -eq 1 ] && [ -t 0 ] && [ -t 1 ] && [ -n "${SHELL:-}" ]; then
  info "シェルを再起動します"
  exec "$SHELL" -l
else
  echo "反映するには: exec \$SHELL -l"
fi
