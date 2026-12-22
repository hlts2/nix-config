# Sample Helix setup that mirrors the Neovim config in hlts2/dotfiles
# (nvim/, branch feat/add-setup) as far as Helix allows. Neovim stays the
# default editor; this only adds `hx` next to it.
#
# Opt-in: nothing here applies until a host sets `programs.helix.enable`.
#
# Mapping rule: Helix-native keys are kept wherever they already cover an nvim
# mapping, and a key is only rebound when that does not drop a native command
# from the keymap. Where Helix has no equivalent, a short "nvim:" comment says
# so instead of faking it.
{ pkgs, ... }:

let
  # Helix runs a single formatter command per language and pipes the buffer
  # through stdin/stdout, so conform.nvim's formatter chains become one script.
  # pipefail matters: without it a failing first stage hands empty input to
  # the second, which "succeeds" and replaces the buffer with nothing.
  goFormat = pkgs.writeShellScript "helix-go-format" ''
    set -euo pipefail
    ${pkgs.gotools}/bin/goimports | ${pkgs.gofumpt}/bin/gofumpt
  '';

  # Same arguments as conform.nvim's ruff_organize_imports and ruff_format:
  # sort imports first, then format. $1 is the buffer path, so ruff picks up
  # the project's own configuration.
  pythonFormat = pkgs.writeShellScript "helix-python-format" ''
    set -euo pipefail
    ${pkgs.ruff}/bin/ruff check --fix --force-exclude --select=I001 --exit-zero --no-cache --stdin-filename "$1" - \
      | ${pkgs.ruff}/bin/ruff format --force-exclude --stdin-filename "$1" -
  '';

  # biome, eslint and graphql only attach inside projects that carry their
  # config, like their nvim-lspconfig root_dir/workspace_required settings.
  biomeRoots = [
    "biome.json"
    "biome.jsonc"
  ];
  eslintRoots = [
    "eslint.config.*"
    ".eslintrc*"
  ];
  graphqlRoots = [
    ".graphqlrc*"
    ".graphql.config.*"
    "graphql.config.*"
  ];

  # biome comes first so it formats when the project has a biome config;
  # otherwise formatting falls through to vtsls, like conform's
  # lsp_format = "fallback".
  jsLanguageServers = [
    "biome"
    "vtsls"
    "vscode-eslint-language-server"
    "graphql-language-service"
  ];
  jsLanguage = name: {
    inherit name;
    language-servers = jsLanguageServers;
    auto-format = true;
  };
in
{
  programs.helix = {
    # Replaces mason.nvim + mason-tool-installer: these are on hx's PATH only.
    # The wrapper appends them to PATH, so a project's own copy (direnv,
    # node_modules/.bin on PATH) still wins.
    # Left out on purpose, as in the nvim setup: rust-analyzer/rustfmt/clippy
    # (rustup picks the project toolchain), zig (zig fmt) and terraform.
    extraPackages = with pkgs; [
      basedpyright
      biome
      # proto formatting only, see the protobuf language below.
      buf
      gopls
      graphql-language-service-cli
      helm-ls
      lua-language-server
      nil
      nixd
      nixfmt
      ruff
      sql-formatter
      stylua
      terraform-ls
      # json and eslint language servers.
      vscode-langservers-extracted
      vtsls
      yaml-language-server
      # Pinned like the nvim setup (zls 0.16.0): zls has to match the zig
      # version of the project.
      zls_0_16
    ];

    settings = {
      # tokyonight.nvim "storm", plus modes.nvim cursor colours (see themes).
      theme = "tokyonight_storm_modes";

      editor = {
        # clipboard=unnamedplus: yank and paste go through the system clipboard.
        default-yank-register = "+";

        cursorline = true;
        color-modes = true;
        true-color = true;

        # completeopt=menuone,noselect,noinsert: nothing is inserted until an
        # item is accepted. nvim-cmp asks the LSP from the first character and
        # pops up without a noticeable delay.
        preview-completion-insert = false;
        completion-trigger-len = 1;
        completion-timeout = 5;

        # Tab only cycles the completion menu / inserts a tab in nvim; Helix's
        # smart-tab would jump to the end of the syntax node instead.
        smart-tab.enable = false;

        # conform's "_" = trim_whitespace.
        trim-trailing-whitespace = true;

        # CursorHold -> vim.diagnostic.open_float: show every diagnostic of
        # the cursor line, nothing on other lines (nvim 0.11 has virtual_text
        # off by default).
        inline-diagnostics.cursor-line = "hint";

        # lualine-lsp-progress.
        lsp.display-progress-messages = true;

        # list + listchars (nvim defaults "tab:> ,nbsp:+" plus the added
        # "eol:↴"). nvim: "trail:-" has no equivalent; Helix renders either
        # all spaces or none.
        whitespace = {
          render = {
            tab = "all";
            nbsp = "all";
            newline = "all";
          };
          characters = {
            tab = ">";
            tabpad = " ";
            nbsp = "+";
            newline = "↴";
          };
        };

        # indent-blankline. nvim: it shades indent levels with alternating
        # backgrounds; Helix can only draw a guide character.
        indent-guides.render = true;

        # lualine sections: mode | branch diagnostics | filename lsp_progress
        # ... encoding fileformat filetype | progress | location.
        # nvim: lualine's diff counts and searchcount have no element.
        statusline = {
          left = [
            "mode"
            "version-control"
            "diagnostics"
            "file-name"
            "read-only-indicator"
            "file-modification-indicator"
            "spinner"
          ];
          right = [
            "file-encoding"
            "file-line-ending"
            "file-type"
            "position-percentage"
            "position"
          ];
        };
      };

      keys.normal = {
        # <C-h/j/k/l> -> <C-w>h/j/k/l
        C-h = "jump_view_left";
        C-j = "jump_view_down";
        C-k = "jump_view_up";
        C-l = "jump_view_right";

        # yazi.nvim <C-n>: Yazi as a file picker, from the Yazi docs
        # (https://yazi-rs.github.io/docs/tips/, "File tree picker in Helix"). The escape
        # sequence restores Helix's alternate screen after Yazi exits.
        C-n = [
          ":sh rm -f /tmp/helix-yazi-chooser"
          ":insert-output ${pkgs.yazi}/bin/yazi \"%{buffer_name}\" --chooser-file=/tmp/helix-yazi-chooser"
          ":sh printf \"\\x1b[?1049h\\x1b[?2004h\" > /dev/tty"
          ":open %sh{cat /tmp/helix-yazi-chooser}"
          ":redraw"
          ":set mouse false"
          ":set mouse true"
        ];

        # Telescope <leader>f*. Helix's own space f (file picker) moves to
        # space f f; everything else here is also on its native key.
        space.f = {
          f = "file_picker"; # find_files
          g = "global_search"; # live_grep (native: space /)
          b = "buffer_picker"; # buffers (native: space b)
          d = "goto_definition"; # lsp_definitions (native: gd)
          i = "goto_implementation"; # lsp_implementations (native: gi)
          r = "goto_reference"; # lsp_references (native: gr)
          t = "goto_type_definition"; # lsp_type_definitions (native: gy)
          s = "symbol_picker"; # lsp_document_symbols (native: space s)
          S = "workspace_symbol_picker"; # lsp_workspace_symbols (native: space S)
        };
      };

      keys.insert = {
        # nvim-cmp <C-Space>. Helix's own key is C-x.
        C-space = "completion";
        # Leave insert mode with C-c, as in Vim.
        C-c = "normal_mode";
      };

      # Leave select (visual) mode with C-c, as in Vim.
      keys.select.C-c = "normal_mode";
    };

    # modes.nvim: insert and visual tint the cursor. nvim: its copy/delete
    # flashes and the per-mode cursorline colour have no theme key.
    themes.tokyonight_storm_modes = {
      inherits = "tokyonight_storm";
      "ui.cursor.primary.insert" = {
        fg = "#24283b";
        bg = "#78ccc5";
      };
      "ui.cursor.primary.select" = {
        fg = "#24283b";
        bg = "#9745be";
      };
    };

    languages = {
      # Servers Helix has no built-in definition for.
      language-server = {
        biome = {
          command = "biome";
          args = [ "lsp-proxy" ];
          required-root-patterns = biomeRoots;
        };
        vtsls = {
          command = "vtsls";
          args = [ "--stdio" ];
        };

        vscode-eslint-language-server.required-root-patterns = eslintRoots;
        graphql-language-service.required-root-patterns = graphqlRoots;

        # Python is split between two servers, as in nvim: basedpyright does
        # types and completion, ruff lints and formats.
        basedpyright.config.basedpyright = {
          # basedpyright's default "recommended" mode buries real errors in
          # style hints on existing code.
          analysis.typeCheckingMode = "standard";
          disableOrganizeImports = true;
        };

        # rustaceanvim default_settings.
        rust-analyzer.config = {
          imports = {
            granularity.group = "module";
            prefix = "self";
          };
          diagnostics.enable = true;
          check.command = "clippy";
          procMacro = {
            enable = true;
            ignored = {
              async-trait = [ "async_trait" ];
              napi-derive = [ "napi" ];
              async-recursion = [ "async_recursion" ];
            };
          };
        };

        yaml-language-server.config.yaml.schemas = {
          kubernetes = [
            "*deployment.yaml"
            "*daemonset.yaml"
            "*service.yaml"
            "*configmap.yaml"
            "*pdb.yaml"
            "secret.yaml"
            "*job.yaml"
            "*cronjob.yaml"
          ];
          "https://json.schemastore.org/kustomization.json" = "kustomization.yaml";
        };
      };

      # Every language that conform.nvim formats on save gets auto-format
      # (rust, zig and hcl/terraform already have it in Helix's defaults).
      # language-servers is set where Helix's default list differs from the
      # servers nvim enabled.
      language = [
        {
          name = "go";
          # nvim did not run golangci-lint.
          language-servers = [ "gopls" ];
          formatter.command = "${goFormat}";
          auto-format = true;
        }
        {
          name = "python";
          language-servers = [
            "basedpyright"
            {
              name = "ruff";
              # Hover belongs to basedpyright, as in nvim.
              except-features = [ "hover" ];
            }
          ];
          formatter = {
            command = "${pythonFormat}";
            args = [ "%{buffer_name}" ];
          };
          auto-format = true;
        }
        (jsLanguage "javascript")
        (jsLanguage "jsx")
        (jsLanguage "typescript")
        (jsLanguage "tsx")
        {
          name = "json";
          language-servers = [
            "biome"
            "vscode-json-language-server"
          ];
          auto-format = true;
        }
        {
          name = "css";
          # nvim had no CSS server, only biome.
          language-servers = [ "biome" ];
          auto-format = true;
        }
        {
          name = "lua";
          formatter = {
            command = "stylua";
            args = [
              "--stdin-filepath"
              "%{buffer_name}"
              "-"
            ];
          };
          auto-format = true;
        }
        {
          name = "nix";
          # nil_ls root markers. nil and nixd both run, as in nvim (also
          # Helix's default list).
          roots = [
            "flake.nix"
            "default.nix"
          ];
          language-servers = [
            "nil"
            "nixd"
          ];
          formatter.command = "nixfmt";
          auto-format = true;
        }
        {
          name = "protobuf";
          # `buf format` cannot read stdin, so buf's language server does the
          # formatting. Only that: nvim ran no proto language server.
          language-servers = [
            {
              name = "buf";
              only-features = [ "format" ];
            }
          ];
          auto-format = true;
        }
        {
          name = "sql";
          formatter.command = "sql-formatter";
          auto-format = true;
        }
        {
          name = "yaml";
          # nvim did not run ansible-language-server.
          language-servers = [ "yaml-language-server" ];
        }
      ];
    };
  };
}
