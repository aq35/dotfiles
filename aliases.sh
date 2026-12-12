# shellcheck shell=bash
# =============================================================================
# aliases.sh — macOS(Zsh) / Ubuntu(Bash,Zsh) 共通の Git 短縮コマンド集
# 読み込み: install.sh が ~/.bashrc / ~/.zshrc に自動追記します
# =============================================================================

# 非対話シェルでは何もしない（scp 等を壊さない）
case $- in *i*) ;; *) return 0 2>/dev/null || exit 0 ;; esac

# ---------- 色の定義（NO_COLOR 指定時・非TTY時は無効化） ----------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  _R=$'\033[0m'; _B=$'\033[1m'; _D=$'\033[2m'
  _RED=$'\033[31m'; _GRN=$'\033[32m'; _YLW=$'\033[33m'
  _BLU=$'\033[34m'; _MAG=$'\033[35m'; _CYN=$'\033[36m'
else
  _R=''; _B=''; _D=''; _RED=''; _GRN=''; _YLW=''; _BLU=''; _MAG=''; _CYN=''
fi

# 内部ヘルパー: コマンドの存在確認 / デフォルトブランチ名
_has() { command -v "$1" >/dev/null 2>&1; }
_git_base() {
  local b
  b=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')
  printf '%s' "${b:-main}"
}

# _run: 実行するコマンドを淡色で表示してから実行（stderr に出すのでパイプを汚さない）
#   DOTFILES_QUIET=1 で非表示
_run() {
  [ -n "${DOTFILES_QUIET:-}" ] || printf '%s$ %s%s\n' "$_D" "$*" "$_R" >&2
  "$@"
}
# _def <名前> <コマンド...>: 実行内容を表示する短縮コマンド（関数）を定義
_def() {
  local n="$1"; shift
  unalias "$n" 2>/dev/null
  eval "$n() { _run $* \"\$@\"; }"
}

# =============================================================================
# 1. 基本セット
# =============================================================================
alias g='git'
_def gs    git status
_def ga    git add
_def gaa   git add .
_def gc    git commit -m
_def gl    git pull
_def gf    git fetch origin
_def gfp   git fetch origin --prune
_def gsw   git switch
_def gswc  git switch -c
_def gcm   git switch main
_def gb    git branch
_def gbv   git branch -vv
_def gd    git diff
_def glog  git log --oneline -n 10
_def gst   git stash
_def gsta  git stash -u            # 未追跡ファイルも含めて退避
_def gstp  git stash pop
_def gundo git reset --soft 'HEAD~1'
_def gpf   git push --force-with-lease   # 素の -f は封印
# 色付きグラフログ
gg() {
  _run git log --graph --abbrev-commit --decorate --date=relative --all -n 20 \
    --pretty=format:"%C(yellow)%h%Creset %C(green)(%ar)%Creset %C(bold blue)<%an>%Creset%C(auto)%d%Creset %s" "$@"
}

# =============================================================================
# 2. 安全（事故防止）
# =============================================================================
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'

# gp: 保護ブランチへの誤 push を確認付きでガード
unalias gp 2>/dev/null
gp() {
  local br ans
  br=$(git symbolic-ref --short HEAD 2>/dev/null) || { echo "${_RED}git リポジトリではありません${_R}"; return 1; }
  case "$br" in
    main|master|production)
      printf '%s⚠️  保護ブランチ "%s" に直接 push します。続行? [y/N] %s' "$_YLW$_B" "$br" "$_R"
      read -r ans
      case "$ans" in y|Y) ;; *) echo "${_D}中止しました${_R}"; return 1 ;; esac
      ;;
  esac
  _run git push "$@"
}

# ghard: reset --hard の代わり。消す前に stash へ自動退避
ghard() {
  local ans
  _run git status -sb
  _run git diff --stat
  printf '%s⚠️  未コミットの変更を全て破棄します。続行するなら yes と入力: %s' "$_RED$_B" "$_R"
  read -r ans
  [ "$ans" = "yes" ] || { echo "${_D}中止しました${_R}"; return 1; }
  _run git stash push -u -m "ghard-backup-$(date +%Y%m%d-%H%M%S)" >/dev/null \
    && echo "${_GRN}💾 stash に退避済み${_R}（戻す: git stash list → git stash pop）"
}

# gsafe: ステージ済み差分から秘密情報らしき行を検出
gsafe() {
  local hits
  hits=$(git diff --cached -U0 | grep -E '^\+' | grep -Ei \
    'AKIA[0-9A-Z]{16}|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|(api[_-]?key|secret|passwd|password|token)[[:space:]]*[=:]')
  if [ -n "$hits" ]; then
    echo "${_RED}${_B}🚨 秘密情報らしき行が見つかりました:${_R}"
    echo "${_RED}${hits}${_R}"
    return 1
  fi
  echo "${_GRN}✅ 怪しい文字列は検出されませんでした${_R}"
}

# =============================================================================
# 3. 便利（定型作業のワンコマンド化）
# =============================================================================

# gclean: マージ済みローカルブランチを一括削除
gclean() {
  local base b
  _run git fetch origin --prune || return 1
  base=$(_git_base)
  [ -n "${DOTFILES_QUIET:-}" ] || printf '%s$ git branch --merged %s | (delete merged)%s\n' "$_D" "$base" "$_R" >&2
  git branch --merged "$base" | grep -v '^\*' | sed 's/^[[:space:]]*//' \
    | grep -vxE 'main|master|develop' \
    | while read -r b; do
        git branch -d "$b" && echo "${_D}🧹 deleted ${b}${_R}"
      done
}

# gsync: デフォルトブランチを最新化（未コミット変更は自動退避）
gsync() {
  local base
  base=$(_git_base)
  _run git fetch origin && _run git switch "$base" && _run git pull --autostash
}

# gwip / gunwip: 作業中断と再開
gwip()   { _run git add -A && _run git commit -m "WIP: $(date +%H:%M)" --no-verify; }
gunwip() {
  case "$(git log -1 --pretty=%s)" in
    WIP:*) _run git reset 'HEAD~1' ;;
    *) echo "${_YLW}直近のコミットは WIP ではありません${_R}"; return 1 ;;
  esac
}

# dsync: dotfiles を同期してシェルへ再読込
dsync() {
  local d="${DOTFILES_DIR:-$HOME/dotfiles}"
  _run git -C "$d" pull --rebase --autostash && . "$d/aliases.sh" \
    && echo "${_GRN}✅ dotfiles を同期して再読込しました${_R}"
}

# mkcd: ディレクトリ作成と移動を同時に
mkcd() { _run mkdir -p -- "$1" && { [ -n "${DOTFILES_QUIET:-}" ] || printf '%s$ cd %s%s\n' "$_D" "$1" "$_R" >&2; cd -- "$1"; } || return 1; }

# ネットワーク系
alias ports='lsof -i -P -n | grep LISTEN'
alias myip='curl -s ifconfig.me; echo'

# =============================================================================
# 4. 楽しい（可視化・モチベーション）
# =============================================================================

# gtoday: 今日の成果レポート
gtoday() {
  local me
  me=$(git config user.name)
  echo "${_CYN}${_B}📅 今日の成果 ($(date +%F))${_R}"
  git log --all --since=midnight --author="$me" \
    --pretty="  %C(yellow)%h%Creset %s %C(dim)(%ar)%Creset"
  git log --all --since=midnight --author="$me" --numstat --pretty=tformat: \
    | awk -v g="$_GRN" -v r="$_RED" -v y="$_YLW" -v z="$_R" \
        'NF==3{a+=$1; d+=$2; f++} END{printf "%s✨ %d files%s  %s+%d%s  %s-%d%s\n", y,f,z, g,a,z, r,d,z}'
}

# cmdrank: よく使うコマンドのランキング（グラデーション棒グラフ）
cmdrank() {
  fc -l 1 | awk '{print $2}' | grep -v '^$' | sort | uniq -c | sort -rn | head -"${1:-10}" \
    | awk -v z="$_R" -v c1="$_GRN" -v c2="$_YLW" -v c3="$_RED" '
        NR==1{max=$1}
        { n=int($1*30/max); col=(n>=20)?c3:(n>=10)?c2:c1; bar="";
          for(i=0;i<n;i++) bar=bar"█";
          printf "%5d  %-14s %s%s%s\n",$1,$2,col,bar,z }'
}

# gstreak: 連続コミット日数
gstreak() {
  local n=0 d me
  me=$(git config user.name)
  while [ "$n" -lt 365 ]; do
    d=$(date -d "-$n day" +%F 2>/dev/null || date -v-"$n"d +%F)
    git log --all --since="$d 00:00" --until="$d 23:59:59" --author="$me" --pretty=%h \
      | grep -q . || break
    n=$((n+1))
  done
  echo "${_YLW}🔥 ${_B}${n}日${_R}${_YLW}連続でコミット中${_R}"
}

# =============================================================================
# 5. モダンツール連携（入っている場合のみ有効化）
# =============================================================================

# ls: eza があれば優先、無ければ OS 標準の色付き ls
if _has eza; then
  alias ls='eza --icons --group-directories-first'
  alias ll='eza -lah --git --icons --group-directories-first'
elif ls --color=auto / >/dev/null 2>&1; then
  alias ls='ls --color=auto'; alias ll='ls -lah --color=auto'
else
  alias ls='ls -G'; alias ll='ls -lahG'
fi
alias grep='grep --color=auto'

# bat: Ubuntu では batcat という名前
if _has bat; then alias cat='bat --paging=never'
elif _has batcat; then alias bat='batcat'; alias cat='batcat --paging=never'; fi
_has rg && alias rgi='rg -i'

# zoxide: z <キーワード> でワープ
if _has zoxide; then
  if [ -n "${ZSH_VERSION:-}" ]; then eval "$(zoxide init zsh)"
  elif [ -n "${BASH_VERSION:-}" ]; then eval "$(zoxide init bash)"; fi
fi

# fzf: Ctrl+R 履歴検索 / Ctrl+T ファイル検索 + ブランチ切替
if _has fzf; then
  export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:---height=40% --layout=reverse --border --color=fg+:bright-white,hl:green,hl+:bright-green,pointer:magenta,prompt:cyan,info:yellow}"
  if [ -n "${ZSH_VERSION:-}" ]; then
    # shellcheck disable=SC1090
    source <(fzf --zsh 2>/dev/null) 2>/dev/null \
      || { [ -f /usr/share/doc/fzf/examples/key-bindings.zsh ] && . /usr/share/doc/fzf/examples/key-bindings.zsh; }
  elif [ -n "${BASH_VERSION:-}" ]; then
    eval "$(fzf --bash 2>/dev/null)" 2>/dev/null \
      || { [ -f /usr/share/doc/fzf/examples/key-bindings.bash ] && . /usr/share/doc/fzf/examples/key-bindings.bash; }
  fi

  # gsf: ブランチをあいまい検索して切り替え
  gsf() {
    local b
    b=$(git branch --all --color=always --sort=-committerdate \
        | grep -v HEAD \
        | fzf --ansi --preview 'git log --oneline --color=always -n 15 $(echo {} | sed "s/^[* ]*//; s|remotes/origin/||")' \
        | sed 's/^[* ]*//; s|remotes/origin/||') || return 1
    [ -n "$b" ] && git switch "$b"
  }
fi
