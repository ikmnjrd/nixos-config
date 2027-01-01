# nixos-config

このリポジトリは、メインPC `legoship` とサブPC `nixos` の NixOS 構成を
管理するための信頼できる唯一の情報源です。NixOS 26.05 ブランチに固定した
Flake を使用しています。

## 初期セットアップ

このリポジトリは、現在の `/etc/nixos` の内容を元に作成しました。
緊急時に `/etc/nixos` から設定を取り込んでも Flake のサポートが
失われないように、サブPC側の Nix の設定は `hosts/nixos/repository.nix` に
分離しています。ユーザーの開発環境は Home Manager を使い、共通設定を
`home/ikd.nix`、メインPC `legoship` の適用設定を `home/ike.nix` で管理します。
メインPC `legoship` は `hosts/legoship` で管理します。

初回の切り替え前に設定内容を確認し、次を実行します。

```sh
./bin/nixos-config check
./bin/nixos-config build
sudo nixos-rebuild switch \
  --option experimental-features "nix-command flakes" \
  --flake "path:$PWD#legoship"
```

リポジトリは `main` をデフォルトブランチとして初期化済みです。
初回の切り替えによりHome Managerのユーザー環境が作成され、
`nix-command` と `flakes` が継続的に有効になります。

## 日常的な操作

共通のシステム設定は `hosts/common`、メインPC固有の設定は `hosts/legoship`、
サブPC固有の設定は `hosts/nixos`、共通のユーザー環境は `home/ikd.nix`、
メインPCのユーザー環境は `home/ike.nix` 以下を編集し、検証してから反映します。
`./bin/nixos-config` はデフォルトで現在のホスト名を対象にします。
別ホストの構成を確認またはビルドする場合は `NIXOS_CONFIG_HOST=<host>` を
付けます。`test` と `switch` は、対象ホスト名と現在のホスト名が一致する
場合だけ実行できます。

```sh
./bin/nixos-config check
./bin/nixos-config build
./bin/nixos-config test
./bin/nixos-config switch
```

```sh
NIXOS_CONFIG_HOST=legoship ./bin/nixos-config check
NIXOS_CONFIG_HOST=legoship ./bin/nixos-config build
```

`test` は起動時のデフォルト世代を変更せず、一時的に構成を有効化します。
動作を確認した後に `switch` を実行します。

緊急時に `/etc/nixos` を直接編集した場合は、表示される差分を確認してから、
管理対象の2ファイルだけを取り込みます。

```sh
./bin/nixos-config sync-from-etc
```

通常の編集場所として `/etc/nixos` を使用しないでください。
`configuration.bak.nix` は意図的に管理対象外としています。
リポジトリだけを変更した後に `/etc/nixos` との差分があるのは正常です。
`/etc/nixos` に意図した緊急修正が含まれている場合を除き、
`sync-from-etc` による取り込みは行わないでください。古い設定に戻る可能性が
あります。

## Flatpak アプリケーション

システム全体で使用する Flatpak アプリケーションとリモートは
`hosts/common/flatpak.nix` で宣言します。Flathub は自動的に登録され、
宣言したアプリケーションは NixOS の有効化後に
`flatpak-managed-install` systemd サービスによってインストールされます。

Flathub のアプリケーションを追加する場合は、そのアプリケーション ID を
`services.flatpak.packages` に追加します。

Brave（`com.brave.Browser`）は HTTP、HTTPS、HTML、XHTML の既定アプリです。
Flatpak アプリケーションは NixOS の有効化時、および毎週月曜日と木曜日の
午前3時に更新されます。

初回の有効化では、宣言したアプリケーションがシステム全体のインストールへ
移行します。`flatpak list --system` に表示されることを確認した後、
ランチャーの重複を避けるため、以前のユーザー単位のインストールを削除します。

```sh
flatpak uninstall --user com.brave.Browser
```

## 1Password

1Password CLIとデスクトップアプリは、NixOSの組み込みモジュールでインストールします。
セットアップ方法は[1Password CLIの公式手順](https://www.1password.dev/cli/get-started#nixos)を参照してください。

```sh
./bin/nixos-config switch
```

構成の反映後、デスクトップアプリでCLI連携を有効にして動作を確認します。

```sh
op --version
op vault list
```

## AI 開発ツール

Claude Code と Codex CLI は、Nixpkgs や Flake の更新待ちを避けるため、
ツール本体を宣言的管理から外しています。NixOS 側では更新に必要な `curl` と
ユーザー用の更新コマンドだけを管理します。Codex Desktop for Linux は
Home Manager で導入し、Computer Use UI、mobile remote-control、
remote-control app-server を有効化します。Codex CLI の本体は公式インストーラの
standalone 配置 (`~/.codex/packages/standalone/current/bin/codex`) を使い、
ラッパー経由でターミナルと Desktop の双方から参照します。

[T3 Code](https://github.com/pingdotgg/t3code/blob/main/docs/user/install.md) は
両ホストの Home Manager で導入します。構成の反映後、アプリ一覧の「T3 Code」
または `t3code-desktop` で起動できます。CLI は `t3` です。
Codex CLI はターミナルと同じものを使います。
T3 Code の更新時は、リポジトリで `nix flake update nixpkgs-unstable` を実行し、
構成を再反映します。

Claude Code と Codex CLI の初回インストールと更新は、各ユーザーで次を実行します。

```sh
ai-tools-update
```

このコマンドは公式インストーラを使い、Claude Code は `latest` チャンネル、
Codex CLI は公式 Codex インストーラの最新版へ更新します。Claude Code の
インストール先は `~/.local/bin`、Codex CLI は standalone 配置
(`~/.codex/packages/standalone/`) です。Codex のインストーラは非対話モードで実行するため、
更新後に Codex を起動するかは尋ねません。さらに、`~/workspace/nixos-config`
が存在する場合は `codex-desktop-linux` の flake input も更新します。

構成の反映後は、Home Manager の user timer が毎日バックグラウンドで
`ai-tools-update` を実行します。手動で状態を確認するには次を実行します。

```sh
systemctl --user list-timers ai-tools-update.timer
systemctl --user status ai-tools-update.service
```

NixOS の構成を反映した直後は、古い Nix 管理版の `claude` や `codex` が
残っていないか確認します。

```sh
which -a claude codex
```

### エージェントスキル

Claude Code と Codex のユーザー共通スキルは [skills CLI](https://skills.sh) で
管理します。グローバルの実体は `~/.agents/skills` に置かれ、Claude Code の
`~/.claude/skills` にはそこへのシンボリックリンクが作られます。Codex は
`~/.agents/skills` を直接読みます。`claude-fw` は `CLAUDE_CONFIG_DIR` を
分けているため、Home Manager が `~/.claude-fw/skills` から
`~/.agents/skills` へシンボリックリンクを張ります。`codex-fw` は同じ
`~/.agents/skills` を読むため追加設定はありません。

skills CLI は Node.js を必要とするため、直接インストールせず `nix shell` で実行します。

```sh
# 個人スキルの導入と更新
nix shell nixpkgs#nodejs -c npx -y skills add ikmnjrd/skills -g -a claude-code -a codex --skill '*' -y
nix shell nixpkgs#nodejs -c npx -y skills update -g

# poteto氏のpstack
nix shell nixpkgs#nodejs -c npx -y skills add backnotprop/pstack -g -a claude-code -a codex --skill '*' -y
```

pstack の `poteto-mode` は一部のスクリプトで `bun` を使うため、Home Manager で
導入しています。導入後は Claude Code で `/setup-pstack`、Codex で
`$setup-pstack` を実行してモデル設定を作成します。Claude Code は
`~/.claude/rules/pstack-models.md`、その他のハーネスは
`~/.agents/pstack-models.md` に書き込みます。`-fw` のスレッドでは利用できる
モデルが Nexus Auto だけなので、`auto` または `inherit-parent` を指定します。

以前の copy モードで `~/.claude/skills` と `~/.codex/skills` に直接入れた
スキルがある場合は、二重読み込みを避けるため `~/.codex/skills` 側のコピーを
削除してから入れ直します。`~/.codex/skills/.system` と
`~/.claude/skills/synced` はエージェントが管理するため残します。

### T3 Code で Fireworks Nexus Pro を使う

構成を反映すると、通常の Codex・Claude Code と併用できる `codex-fw` と
`claude-fw` が入ります。既存の CLI 本体を使うため、Nexus CLI の導入や
`nexus codex`、`nexus claude` の実行は不要です。

1. [Nexus の API Keys](https://nexus.fireworks.ai/settings/api-keys) でキーを作成します。
   [Fireworks Platform とは契約と利用枠が別です](https://docs.fireworks.ai/nexus/plans)。
2. T3 Code を終了し、使うホストのターミナルで `t3-nexus-setup` を実行します。
   キーを入力すると GNOME Keyring に保存し、T3 の設定にプロバイダーを追加します。
   キーの更新時も同じコマンドを使います。
3. T3 Code を起動し、新規スレッドのモデル選択で `codex-fw` または
   `claude-fw` の **Nexus Auto** を選びます。Claude の標準モデル名が
   一覧に残る場合も、Nexus Auto を選んでください。
4. 短い依頼を送り、数分後に [Nexus Home](https://nexus.fireworks.ai/) で
   5 時間枠と月間枠の使用量を確認します。

どちらも [Fireworks のオープンモデルに限定](https://docs.fireworks.ai/nexus/open-models)
しています。これらのスレッドでは依頼内容や参照したコードが Fireworks に送信されます。
設定と履歴は `~/.codex-fw`、`~/.claude-fw` に分かれるため、通常版からの切り替えは
新規スレッドで行います。ターミナルでも同名のコマンドで起動できます。

## ロールバック

### CA秘密鍵漏洩への応急処置

`bin/ca-emergency-update` は、CVE-2026-111943への対策として、現在のシステム用CAバンドルから `hosts/common/configuration.nix` で指定した4つのCAを除外します。
この共通設定により、両ホストでOS更新後も除外を維持します。
ダウンロードは行いません。
OS更新前に信頼ストアを修正する必要がある場合、リポジトリのルートで実行します。

```sh
bash bin/ca-emergency-update --check
sudo bash bin/ca-emergency-update --apply
```

`--check` はバンドルの生成・検査だけを行います。
`--apply` は元ファイルを `/var/lib/nixos-ca-emergency.*` に退避し、システム用バンドル3か所を差し替えてNixデーモンを再起動します。
末尾に `Emergency CA bundles installed; nix-daemon restarted.` と表示されれば完了です。
エラー時はOS更新を開始せず、表示された退避先とエラーを確認してください。
ブラウザ、コンテナ、アプリ独自の証明書ストアは対象外です。

この差し替えは応急処置です。
再起動や旧世代への切り戻しで元のバンドルに戻る可能性があるため、続けてCA対策を含む構成をビルド・適用してください。
退避したバンドルを復元すると除外前の信頼状態に戻るため、通常の切り戻しには使用しません。

### システム世代の切り戻し

過去の世代を一覧表示し、以前の構成へ戻すには次を実行します。

```sh
sudo nixos-rebuild list-generations
sudo nixos-rebuild switch --rollback
```

各ホストの `hardware-configuration.nix` は、そのマシンのディスクや
ハードウェア構成を記述しているため管理対象に含めていますが、通常は手動で
編集しません。

## Home Manager

`home/.gitconfig` は
`https://github.com/ikmnjrd/dotfiles/blob/main/.gitconfig` から取り込んだ
設定です。Home Managerが `/home/ikd/.gitconfig` をNix store内の
管理対象ファイルへリンクします。

`home/ikd.nix` はGit、Git LFS、GitHub CLI、Neovim、foot、Zsh、tmux、
fzf、batと開発用CLIをユーザー単位で管理する共通モジュールです。
`home/ike.nix` は同じ設定をメインPCの `/home/ike` に適用します。
既存の管理対象ファイルと
衝突した場合は、初回の有効化時に拡張子 `.hm-backup` で退避します。
`nixos` の `ikd` では、既存の `.hm-backup` がある場合も連番付きのバックアップに保持し、有効化を継続します。

## Remote development host

PCまたはMac側の `remote-dev` CLIから、Git worktreeを
`/home/ikd/workspace/remote-dev/<host>/<project>/<slot>/src` へ
一方向同期して実行できます。NixOS側のコピーは実行専用であり、直接編集
しません。

初回は各ホストで専用鍵を作成します。

```sh
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_nixos_remote_dev
cat ~/.ssh/id_ed25519_nixos_remote_dev.pub
```

表示された公開鍵を `hosts/nixos/remote-dev-keys.nix` に追加して
`./bin/nixos-config test` を実行します。鍵リストが空の間だけSSHの
パスワード認証が維持され、1本以上追加すると鍵認証専用へ切り替わります。
PCとMacの両方から接続できることを確認してから `switch` してください。

この構成では次も有効になります。

- `nixos.local` で到達するためのAvahi/mDNS
- Docker EngineとDocker Compose
- SSH切断後も開発unitを維持するuser linger
- AC接続中の自動サスペンド無効化
- `remote-dev-helper` によるslot、ポート、systemd user unitの管理

開発サーバーはNixOSのloopbackだけに公開し、NixOS本体のブラウザから
`remote-dev status` が表示するURLを開きます。NixOS再起動後は古いソースや
秘密情報で自動起動せず、ホストから再度 `remote-dev up` を実行します。
