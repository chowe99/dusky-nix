{
  config,
  pkgs,
  lib,
  dusky,
  ...
}: let
  matugenSrc = "${dusky}/.config/matugen";

  # dusky-nix vibrant variants, laid over upstream's templates (ours win).
  overrides = {
    "btop.theme" = ../../assets/templates/btop.theme;
    "omp-theme.omp.json" = ../../assets/templates/omp-theme.omp.json;
  };

  mergedTemplates = pkgs.runCommand "matugen-templates-merged" {} ''
    mkdir -p $out
    cp -a ${matugenSrc}/templates/* $out/
    ${lib.concatStrings (lib.mapAttrsToList (n: f: "cp -f ${f} $out/${n}\n") overrides)}
  '';

  # A template our config.toml names but upstream deleted makes matugen
  # abort the whole run (every theme change fails), so catch it at eval.
  missingTemplates =
    lib.filter (n: !(overrides ? ${n} || builtins.pathExists "${matugenSrc}/templates/${n}"))
    (map (lib.removePrefix prefix) (lib.filter (lib.hasPrefix prefix)
      (lib.mapAttrsToList (_: t: t.input_path)
        (builtins.fromTOML (builtins.readFile ./matugen-config.toml)).templates)));
  prefix = "~/.config/matugen/templates/"; # command_runner's /dev/null is a hooks-only entry
in {
  assertions = [
    {
      assertion = missingTemplates == [];
      message = "matugen-config.toml names templates upstream no longer ships: ${toString missingTemplates}";
    }
  ];

  # Deploy matugen config.toml with patched post_hooks
  # Post hooks use packaged script names on $PATH instead of ~/user_scripts/...
  xdg.configFile."matugen/config.toml".source = ./matugen-config.toml;

  # Deploy merged templates (upstream + dusky-nix overrides)
  xdg.configFile."matugen/templates" = {
    source = mergedTemplates;
    recursive = true;
  };

  # Deploy all presets
  xdg.configFile."matugen/presets" = {
    source = "${matugenSrc}/presets";
    recursive = true;
  };

  home.packages = [pkgs.matugen pkgs.oh-my-posh];

  # Oh My Posh — use matugen-generated theme, fallback to built-in
  programs.zsh.initContent = lib.mkBefore ''
    _omp_theme="$HOME/.config/matugen/generated/omp-theme.omp.json"
    if [[ ! -f "$_omp_theme" ]]; then
      _omp_theme="${pkgs.oh-my-posh}/share/oh-my-posh/themes/1_shell.omp.json"
    fi
    eval "$(${pkgs.oh-my-posh}/bin/oh-my-posh init zsh --config "$_omp_theme")"
    unset _omp_theme
  '';

  # Deploy default wallpaper from upstream dusky
  home.activation.deployWallpapers = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run mkdir -p "$HOME/Pictures/wallpapers"
    if [ ! -f "$HOME/Pictures/wallpapers/dusk_default.jpg" ]; then
      run cp "${dusky}/Pictures/wallpapers/dusk_default.jpg" "$HOME/Pictures/wallpapers/"
    fi
  '';

  # Generate default matugen colors on first activation if none exist.
  #
  # Runtime regeneration (Hyprland keybinds, waybar buttons, theme menus) goes
  # through `dusky-theme-ctl`, which is the canonical entry point. We can't use
  # dusky-theme-ctl here because activation runs without a Wayland session —
  # `awww-daemon` would fail to bind. So we call matugen directly, but with the
  # `color` subcommand: matugen 4.0.0's `image` subcommand fails with
  # "IO error: not a terminal" outside a real TTY (which home-manager activation
  # is). `color hex` doesn't hit that code path.
  # After linkGeneration: it reads the linked matugen config.toml + templates.
  home.activation.createMatugenGenerated = lib.hm.dag.entryAfter ["linkGeneration"] ''
    run mkdir -p "$HOME/.config/matugen/generated"
    if [ ! -f "$HOME/.config/matugen/generated/rofi-colors.rasi" ] || [ ! -f "$HOME/.config/matugen/generated/mako-colors.ini" ]; then
      run ${pkgs.matugen}/bin/matugen \
        -c "$HOME/.config/matugen/config.toml" \
        --mode dark \
        --quiet \
        color hex "#7e57c2" || true
    fi
  '';
}
