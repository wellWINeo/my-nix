{ lib, config, ... }:

let
  cfg = config.codingAgents;

  claudeEnabled = cfg.claude.enable && cfg.claude.skills;
  sharedEnabled =
    (cfg.opencode.enable && cfg.opencode.skills) || (cfg.codex.enable && cfg.codex.skills);
  anyTargetEnabled = claudeEnabled || sharedEnabled;
  hasSelection = cfg.skills.enableAll != [ ] || cfg.skills.enable != [ ];
in
{
  options.codingAgents.skills = {
    sources = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          freeformType = (lib.types.attrsOf lib.types.unspecified);
        }
      );
      default = { };
      description = ''
        Skill catalog sources, forwarded to programs.agent-skills.sources.
        Each entry is either { input = "<flake-input-name>"; subdir = "..."; idPrefix = "..."; }
        or { path = ./relative-path; idPrefix = "..."; }.
      '';
    };
    enable = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Allowlist of skill IDs to bundle and deploy, of the form
        "<idPrefix>/<skill-name>". Skills not on the allowlist are not deployed.
      '';
    };
    enableAll = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Enable every discovered skill from the named sources. An empty list
        disables source-wide selection.
      '';
    };
  };

  config = {
    # NOTE: no `idPrefix` on any source. Claude Code only discovers personal
    # skills one level deep (~/.claude/skills/<skill>/SKILL.md); an idPrefix
    # nests them as ~/.claude/skills/<prefix>/<skill>/ which is never scanned.
    # Skill names are unique across these sources, so a flat layout is safe.
    codingAgents.skills.sources = {
      own = {
        path = ./own;
      };
      superpowers = {
        input = "superpowers";
        subdir = "skills";
      };
      ponytail-skills = {
        input = "ponytail-skills";
        subdir = "skills";
      };
      dotnet = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet/skills";
      };
      dotnet-advanced = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-advanced/skills";
      };
      dotnet-data = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-data/skills";
      };
      dotnet-diag = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-diag/skills";
      };
      dotnet-msbuild = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-msbuild/skills";
      };
      dotnet-nuget = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-nuget/skills";
      };
      dotnet-upgrade = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-upgrade/skills";
      };
      dotnet-ai = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-ai/skills";
      };
      dotnet-test = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-test/skills";
      };
      dotnet-aspnetcore = {
        input = "dotnet-skills";
        subdir = "plugins/dotnet-aspnetcore/skills";
      };
      mattpocock-engineering = {
        input = "mattpocock-skills";
        subdir = "skills/engineering";
        filter.maxDepth = 1;
      };
      mattpocock-productivity = {
        input = "mattpocock-skills";
        subdir = "skills/productivity";
        filter.maxDepth = 1;
      };
      gh-stack = {
        input = "gh-stack-skill";
        subdir = "skills";
      };
    };

    codingAgents.skills.enable = [
      "analyzing-dotnet-performance"
      "assertion-quality"
      "brainstorming"
      "code-review"
      "code-testing"
      "codebase-design"
      "csharp-expert"
      "csharp-refactoring"
      "diagnosing-bugs"
      "dispatching-parallel-agents"
      "domain-modeling"
      "dotnet-webapi"
      "executing-plans"
      "finishing-a-development-branch"
      "gh-stack"
      "grill-me"
      "grilling"
      "humanize-text"
      "migrate-dotnet10-to-dotnet11"
      "msbuild"
      "my-harness-self-improvement"
      "my-implement"
      "my-review"
      "optimizing-ef-core-queries"
      "ponytail"
      "ponytail-review"
      "pr"
      "receiving-code-review"
      "requesting-code-review"
      "research"
      "run-tests"
      "subagent-driven-development"
      "systematic-debugging"
      "tdd"
      "test-anti-patterns"
      "test-driven-development"
      "test-value-evidence"
      "using-git-worktrees"
      "using-superpowers"
      "verification-before-completion"
      "writing-for-agents"
      "writing-plans"
      "writing-skills"
    ];

    programs.agent-skills = lib.mkIf (anyTargetEnabled && hasSelection) {
      enable = true;
      sources = cfg.skills.sources;
      skills.enable = cfg.skills.enable;
      skills.enableAll = cfg.skills.enableAll;
      targets.claude.enable = claudeEnabled;
      targets.agents.enable = sharedEnabled;
    };
  };
}
