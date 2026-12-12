# dotfiles

macOS (Zsh) と Ubuntu / WSL (Bash・Zsh) 共通で使える、Git 短縮コマンド集。
安全ガード・時短ワークフロー・色付きの可視化コマンド入り。

## インストール（1コマンド）

```bash
git clone https://github.com/aq35/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
```

fzf / zoxide / eza / bat / ripgrep もまとめて入れる場合:

```bash
~/dotfiles/install.sh --with-tools
```

`install.sh` がやること（**何度実行しても安全**）:

1. 既存の `~/.gitconfig` / `~/.aliases.sh` を `~/.dotfiles_backup/<日時>/` へ退避
2. `~/.aliases.sh` と `~/.gitconfig` へシンボリックリンク作成
3. 既存 gitconfig の `user.name` / `user.email` を `~/.gitconfig.local` へ引き継ぎ
4. `~/.bashrc` / `~/.zshrc` に目印付きブロックを追記（再実行時は置換、重複しない）
5. シェルを再起動（`--no-restart` で抑止）

## コマンド一覧

### 基本
| コマンド | 内容 |
|---|---|
| `g` | `git` |
| `gs` / `ga` / `gaa` | status / add / add . |
| `gc "msg"` | commit -m |
| `gp` | push（main/master/production は確認付き） |
| `gl` | pull |
| `gf` / `gfp` | fetch origin / fetch --prune |
| `gsw` / `gswc` / `gcm` | switch / switch -c / switch main |
| `gb` / `gbv` | branch / branch -vv |
| `gd` | diff |
| `glog` | 直近10件の oneline ログ |
| `gg` | 🎨 色付きグラフログ |
| `gst` / `gsta` / `gstp` | stash / stash -u / stash pop |
| `gundo` | 直前コミットを取り消し（変更は残す） |
| `gpf` | push --force-with-lease |

### 🛡️ 安全
| コマンド | 内容 |
|---|---|
| `gp` | 保護ブランチへの誤 push ガード |
| `ghard` | reset --hard の代わり。消す前に stash へ自動退避 |
| `gsafe` | ステージ済み差分の秘密情報チェック（`gsafe && git commit`） |
| `rm` `cp` `mv` | `-i` 付き |

### ⚡ 便利
| コマンド | 内容 |
|---|---|
| `gclean` | マージ済みブランチを一括削除 |
| `gsync` | デフォルトブランチを最新化 |
| `gwip` / `gunwip` | WIP コミットで中断 / 復帰 |
| `dsync` | dotfiles を pull して再読込 |
| `mkcd <dir>` | 作成して移動 |
| `ports` / `myip` | 待受ポート一覧 / グローバルIP |

### 🎉 楽しい（色付き）
| コマンド | 内容 |
|---|---|
| `gtoday` | 今日のコミットと +/- 行数 |
| `cmdrank [N]` | よく使うコマンドの棒グラフ |
| `gstreak` | 連続コミット日数 |

### 🔧 モダンツール（入っていれば自動で有効）
| ツール | 効果 |
|---|---|
| `eza` | `ls` / `ll` をアイコン・Git状態付きに |
| `bat` | `cat` をシンタックスハイライト付きに |
| `fzf` | `Ctrl+R` 履歴検索、`gsf` でブランチをあいまい検索して切替 |
| `zoxide` | `z <キーワード>` でワープ |

色を消したい場合は `NO_COLOR=1`。

短縮コマンドは実行前に、実際に走る git コマンドを淡色で `$ git status` のように表示します（stderr 出力なのでパイプは汚れません）。非表示にするには `DOTFILES_QUIET=1`。

## 更新手順

```bash
dsync            # pull して即反映
```

コマンド追加は `aliases.sh` の該当カテゴリに書き、この README の表も更新してください。
個人情報は `~/.gitconfig.local` に置かれ、リポジトリには含まれません。
