{ pkgs, config, ... }:

let
  # キーの取得は各 CLI の認証処理に任せ、シェルや T3 の環境変数に残さない。
  keyHelper = pkgs.writeShellScript "nexus-key" ''
    exec ${pkgs.libsecret}/bin/secret-tool lookup service fireworks-nexus credential api-key
  '';

  # T3 が標準の GPT モデルを選ばないよう、専用のモデル一覧を渡す。
  catalog = pkgs.writeText "nexus-models.json" (builtins.toJSON {
    models = [{
      slug = "nexus/auto";
      display_name = "Nexus Auto";
      description = "Fireworks";
      shell_type = "shell_command";
      visibility = "list";
      supported_in_api = true;
      priority = 1;
      base_instructions = "";
      supported_reasoning_levels = [];
      supports_reasoning_summaries = false;
      support_verbosity = false;
      supports_parallel_tool_calls = true;
      supports_search_tool = true;
      truncation_policy = { mode = "tokens"; limit = 10000; };
      experimental_supported_tools = [];
      auto_review_model_override = "nexus/auto";
      context_window = 1048575;
      input_modalities = [ "text" "image" ];
    }];
  });

in
{
  # T3 の Claude SDK は --settings を指定するので、専用のユーザー設定に置く。
  home.file.".claude-fw/settings.json".text = builtins.toJSON {
    apiKeyHelper = toString keyHelper;
    availableModels = [ "auto" ];
    env = {
      ANTHROPIC_BASE_URL = "https://api.fireworks.ai/inference";
      ANTHROPIC_CUSTOM_HEADERS = "x-nexus-providers: fireworks";
      ANTHROPIC_MODEL = "auto";
      ANTHROPIC_DEFAULT_OPUS_MODEL = "auto";
      ANTHROPIC_DEFAULT_SONNET_MODEL = "auto";
      ANTHROPIC_DEFAULT_HAIKU_MODEL = "auto";
      ANTHROPIC_DEFAULT_FABLE_MODEL = "auto";
      CLAUDE_CODE_SUBAGENT_MODEL = "auto";
      ENABLE_TOOL_SEARCH = "true";
    };
  };

  home.file.".local/bin/codex-fw".source = pkgs.writeShellScript "codex-fw" ''
    set -eu
    export CODEX_HOME="$HOME/.codex-fw"
    ${pkgs.coreutils}/bin/mkdir -p -m 700 "$CODEX_HOME"
    exec "$HOME/.codex/packages/standalone/current/bin/codex" \
      -c 'model_provider="fireworks-ai"' \
      -c 'model="nexus/auto"' \
      -c 'model_catalog_json="${catalog}"' \
      -c 'model_providers.fireworks-ai={name="Fireworks",base_url="https://api.fireworks.ai/inference/v1",wire_api="responses",http_headers={x-nexus-providers="fireworks"},auth={command="${keyHelper}"}}' \
      "$@"
  '';

  # claude-fwはCLAUDE_CONFIG_DIRを分けるため、skills CLIが管理する共有スキルを参照する。
  home.file.".claude-fw/skills".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.agents/skills";

  home.file.".local/bin/claude-fw".source = pkgs.writeShellScript "claude-fw" ''
    set -eu
    export CLAUDE_CONFIG_DIR="$HOME/.claude-fw"
    unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN CLAUDE_CODE_OAUTH_TOKEN
    unset ANTHROPIC_BASE_URL ANTHROPIC_CUSTOM_HEADERS ANTHROPIC_MODEL
    exec "$HOME/.local/bin/claude" "$@"
  '';

  home.packages = [
    (pkgs.writeShellApplication {
      name = "t3-nexus-setup";
      runtimeInputs = with pkgs; [ coreutils jq libsecret ];
      text = builtins.readFile ./scripts/t3-nexus-setup;
    })
  ];
}
