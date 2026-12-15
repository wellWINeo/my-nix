{
  description = "o__ni's nix flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    sbomnix.url = "github:tiiuae/sbomnix";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    miniflux-summarizer = {
      url = "github:wellWINeo/miniflux-summarizer";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-anysync.url = "github:wellWINeo/nix-anysync";
    agent-skills = {
      url = "github:Kyure-A/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    superpowers = {
      url = "github:obra/superpowers";
      flake = false;
    };
    dotnet-skills = {
      url = "github:dotnet/skills";
      flake = false;
    };
    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };
    ponytail-skills = {
      url = "github:dietrichgebert/ponytail";
      flake = false;
    };
    gh-stack-skill = {
      url = "github:github/gh-stack";
      flake = false;
    };
    nixvim = {
      url = "github:nix-community/nixvim/main";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    kaiten-cli = {
      url = "github:ViktorOgnev/kaiten-cli";
      flake = false;
    };
    buildin-skill = {
      url = "github:next-space/buildin-skill";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      ...
    }@inputs:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      overlays = import ./overlays { inherit inputs; };
      nixpkgsFor = forAllSystems (
        system:
        import nixpkgs {
          inherit system overlays;
          config.allowUnfree = true;
        }
      );
      nixpkgsUnstableFor = forAllSystems (
        system:
        import nixpkgs-unstable {
          inherit system overlays;
          config.allowUnfree = true;
        }
      );
      # Select xray from nixpkgs-unstable; applied only on xray hosts.
      xrayOverlay = final: prev: {
        xray = inputs.nixpkgs-unstable.legacyPackages.${prev.stdenv.hostPlatform.system}.xray;
      };
      dnsOutputs = import ./dns/flake-outputs.nix {
        inherit forAllSystems nixpkgsFor;
      };
    in
    {

      # raspberry pi 4
      nixosConfigurations."nixpi" = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = inputs;
        modules = [
          { nixpkgs.overlays = [ xrayOverlay ]; }
          ./machines/nixpi
          ./users/o__ni
        ];
      };

      # VPS 1 CPU, 2GB RAM
      nixosConfigurations."mokosh" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = inputs;
        modules = [
          {
            nixpkgs.overlays = overlays ++ [
              (
                final: prev:
                let
                  packages = inputs.nix-anysync.packages.${prev.stdenv.hostPlatform.system};
                in
                {
                  anytype-cli = packages.anytype-cli;
                  anytype-mcp = packages.anytype-mcp;
                }
              )
              (
                final: prev:
                let
                  package = inputs.miniflux-summarizer.packages.${prev.stdenv.hostPlatform.system}.default;
                in
                {
                  miniflux-summarizer = package.overridePythonAttrs (old: {
                    patches = (old.patches or [ ]) ++ [ ./roles/reading/rss/summarizer/llm-timeout-retries.patch ];
                  });
                }
              )
            ];
          }
          ./machines/mokosh
          ./users/o__ni
        ];
      };

      # VPS 1 CPU, 1GB RAM (RU)
      nixosConfigurations."veles" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = inputs;
        modules = [
          {
            nixpkgs.overlays = overlays ++ [ xrayOverlay ];
          }
          ./machines/veles
          ./users/o__ni
        ];
      };

      nixosConfigurations."stribog" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = inputs;
        modules = [
          { nixpkgs.overlays = overlays ++ [ xrayOverlay ]; }
          ./machines/stribog
          ./users/o__ni
        ];
      };

      # VPS 1 CPU, 1GB RAM (NL)
      nixosConfigurations."buyan" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = inputs;
        modules = [
          { nixpkgs.overlays = [ xrayOverlay ]; }
          ./machines/buyan
          ./users/o__ni
        ];
      };

      # generic DigitalOcean image (any x86_64 droplet)
      nixosConfigurations."do-generic" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = inputs;
        modules = [
          ./common/cache.nix
          ./common/server.nix
          ./users/o__ni
          ./images/do-generic
          { system.stateVersion = "26.11"; }
        ];
      };

      # standalone home-manager for macOS
      homeConfigurations."o__ni@Stepans-MacBook-Pro" = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgsUnstableFor.aarch64-darwin;
        extraSpecialArgs = { inherit inputs; };
        modules = [
          inputs.agent-skills.homeManagerModules.default
          inputs.nixvim.homeModules.nixvim
          ./home
          {
            software.alacritty.enable = true;
            theme.name = "one-dark";
            software.neovim.enable = true;
            codingAgents = {
              claude.enable = true;
              opencode.enable = true;
              codex.enable = true;
            };
          }
        ];
      };

      homeConfigurations."o__ni@DodoBook.local" = inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgsUnstableFor.aarch64-darwin;
        extraSpecialArgs = { inherit inputs; };
        modules = [
          inputs.agent-skills.homeManagerModules.default
          inputs.nixvim.homeModules.nixvim
          ./home
          {
            software.alacritty.enable = true;
            theme.name = "one-half-light";
            software.neovim.enable = true;
            software.kaiten-cli.enable = true;
            software.buildin-cli.enable = true;
            codingAgents.claude.enable = true;
            codingAgents.opencode.enable = true;
          }
        ];
      };

      checks = dnsOutputs.checks;

      apps = dnsOutputs.apps;

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgsFor.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              nixfmt
              nixd
              actionlint
            ];
          };
        }
      );

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgsFor.${system};
        in
        {
          bulwark-webmail = pkgs.bulwark-webmail;
          kaiten-cli = pkgs.kaiten-cli;
        }
        // nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") {
          buildin-cli = pkgs.buildin-cli;
        }
        //
          nixpkgs.lib.optionalAttrs
            (builtins.elem system [
              "x86_64-linux"
              "aarch64-linux"
            ])
            {
              kaiten-mcp = pkgs.kaiten-mcp;
              vulnix = pkgs.vulnix;
              sbomnix = inputs.sbomnix.packages.${system}.sbomnix;
              grype = nixpkgs-unstable.legacyPackages.${system}.grype;
            }
        // dnsOutputs.packages.${system}
        // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          do-image = self.nixosConfigurations."do-generic".config.system.build.digitalOceanImage;
        }
      );
    };
}
