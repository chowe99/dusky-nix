{
  config,
  pkgs,
  lib,
  ...
}: let
  va = config.dusky.voiceAssistant;
in {
  options.dusky.voiceAssistant = {
    searxngUrl = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "http://searxng.lan:8080";
      description = "SearXNG instance (JSON API enabled) the voice assistant's web_search tool queries. Empty: no web search.";
    };
    apiKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/user/1000/openrouter-api-key";
      description = "File holding the OpenRouter API key, read at daemon start when OPENROUTER_API_KEY is not already set.";
    };
  };

  config = {
    # Battery notification service
    systemd.user.services.dusky-battery-notify = {
      Unit = {
        Description = "Dusky battery notification daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.bash}/bin/bash -c 'dusky-battery-notify'";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = ["graphical-session.target"];
    };

    # Shared network sampler for waybar's `dusky_network watch` (upstream's
    # dusky_network.service; replaced the bash network_meter daemon).
    systemd.user.services.dusky_network = {
      Unit = {
        Description = "Dusky network meter (shared Waybar sampler)";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "exec";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky_network daemon";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install.WantedBy = ["graphical-session.target"];
    };

    # Upstream's dusky_waves.service: off by default; `dusky_waves toggle` and
    # the control center start it.
    systemd.user.services.dusky_waves = {
      Unit = {
        Description = "Dusky Waves audio visualizer";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target" "pipewire.service" "wireplumber.service"];
      };
      Service = {
        Type = "exec";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky_waves";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    # Upstream configs launch its Rust apps as $HOME/.local/bin/<name>.
    home.file = lib.genAttrs (map (n: ".local/bin/${n}") ["dusky_center" "dusky_tray" "dusky_network" "dusky_snap" "dusky_overview"]) (f: {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.profileDirectory}/bin/${baseNameOf f}";
    });

    # Mako OSD daemon (hardware key events: caps lock, num lock, keyboard backlight)
    systemd.user.services.dusky-mako-osd = {
      Unit = {
        Description = "Hardware Lock Key OSD Daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky-mako-osd-daemon";
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = ["graphical-session.target"];
    };

    # Kokoro TTS daemon (auto-starts on login, required by voice assistant)
    systemd.user.services.dusky-kokoro-tts = {
      Unit = {
        Description = "Dusky Kokoro TTS daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky-kokoro-tts-daemon";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = ["graphical-session.target"];
    };

    # Parakeet STT daemon (lazy-started by trigger, or auto-start on login)
    systemd.user.services.dusky-parakeet-stt = {
      Unit = {
        Description = "Dusky Parakeet STT daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky-parakeet-stt-daemon";
        Restart = "on-failure";
        RestartSec = 5;
      };
      # Not in WantedBy — started on-demand by trigger script
      # To auto-start: systemctl --user enable dusky-parakeet-stt.service
    };

    # Dusky Voice Assistant daemon (always listening for wake word on login)
    systemd.user.services.dusky-voice-assistant = {
      Unit = {
        Description = "Dusky Voice Assistant daemon";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target" "dusky-kokoro-tts.service"];
        Requires = ["dusky-kokoro-tts.service"];
      };
      Service = {
        Type = "simple";
        ExecStart = "/etc/profiles/per-user/%u/bin/dusky-voice-assistant-daemon";
        Environment =
          lib.optional (va.searxngUrl != "") "DUSKY_SEARXNG_URL=${va.searxngUrl}"
          ++ lib.optional (va.apiKeyFile != null) "DUSKY_OPENROUTER_KEY_FILE=${va.apiKeyFile}";
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install.WantedBy = ["graphical-session.target"];
    };

    # Hyprsunset (blue light filter)
    systemd.user.services.hyprsunset = {
      Unit = {
        Description = "Hyprland sunset (blue light filter)";
        PartOf = ["graphical-session.target"];
        After = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.hyprsunset}/bin/hyprsunset";
        Restart = "on-failure";
        RestartSec = 1;
      };
      Install.WantedBy = ["graphical-session.target"];
    };
  };
}
