#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" T3CODE_HOME="$tmp/t3" PATH="$tmp:$PATH"
settings="$T3CODE_HOME/userdata/settings.json"

# 本物のキーリングには触れず、標準入力で渡された内容を検証する。
cat > "$tmp/secret-tool" <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == store && "$(cat)" == fw_dummy && -z "${FAIL_STORE:-}" ]]
MOCK
chmod +x "$tmp/secret-tool"

setup_nexus() {
  bash -euo pipefail "$root/home/scripts/t3-nexus-setup" <<< fw_dummy
}

setup_nexus
jq -e --arg home "$HOME" '
  .providerInstances["codex-fw"].config.homePath == ($home + "/.codex-fw") and
  .providerInstances["claude-fw"].config.customModels[0].slug == "auto"
' "$settings"
if grep -q fw_dummy "$settings"; then exit 1; fi

# 再登録時には通常版の設定とユーザーの変更を残す。
jq '.providerInstances.codex = {driver:"codex"} | .providerInstances["claude-fw"].enabled = false' \
  "$settings" > "$tmp/original"
cp "$tmp/original" "$settings"
setup_nexus
cmp "$settings" "$tmp/original"

# キー保存の失敗や同名の別設定がある場合に上書きしない。
echo '{}' > "$settings"
if FAIL_STORE=1 setup_nexus; then exit 1; fi
[[ "$(cat "$settings")" == '{}' ]]
echo '{"providerInstances":{"codex-fw":{"driver":"codex"}}}' > "$tmp/conflict"
cp "$tmp/conflict" "$settings"
if setup_nexus; then exit 1; fi
cmp "$settings" "$tmp/conflict"
