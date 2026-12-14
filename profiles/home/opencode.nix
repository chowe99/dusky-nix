# profiles/home/opencode.nix — opencode (terminal AI coding agent) with its
# default settings: no providers, MCP servers or permissions preset. Log in
# with your own provider via `opencode auth login`.
{lib, ...}: {
  programs.opencode = {
    enable = lib.mkDefault true;
    settings."$schema" = "https://opencode.ai/config.json";
  };
}
