{ config, lib, ... }:
let
  isEnabled = config.plugins.snacks.enable && config.khanelivim.dashboard.tool == "snacks";
  showGitHub = isEnabled && config.khanelivim.integrations.accountBacked.enable;
in
{
  __depPackages.colorscript.default = "dwt1-shell-color-scripts";
  dependencies.colorscript.enable = lib.mkDefault isEnabled;
  dependencies.gh.enable = lib.mkIf showGitHub (lib.mkDefault true);

  plugins = {
    snacks = {
      settings = {
        dashboard = lib.mkIf isEnabled {
          sections = [
            {
              header = ''
                ██╗  ██╗██╗  ██╗ █████╗ ███╗   ██╗███████╗██╗     ██╗██╗   ██╗██╗███╗   ███╗
                ██║ ██╔╝██║  ██║██╔══██╗████╗  ██║██╔════╝██║     ██║██║   ██║██║████╗ ████║
                █████╔╝ ███████║███████║██╔██╗ ██║█████╗  ██║     ██║██║   ██║██║██╔████╔██║
                ██╔═██╗ ██╔══██║██╔══██║██║╚██╗██║██╔══╝  ██║     ██║╚██╗ ██╔╝██║██║╚██╔╝██║
                ██║  ██╗██║  ██║██║  ██║██║ ╚████║███████╗███████╗██║ ╚████╔╝ ██║██║ ╚═╝ ██║
                ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝╚══════╝╚═╝  ╚═══╝  ╚═╝╚═╝     ╚═╝
              '';
            }
            {
              icon = " ";
              title = "Keymaps";
              section = "keys";
              gap = 1;
              padding = 1;
            }
            {
              icon = " ";
              title = "Recent Files";
              __unkeyed-1.__raw = "require('snacks').dashboard.sections.recent_files({cwd = true})";
              gap = 1;
              padding = 1;
            }
            {
              icon = " ";
              title = "Projects";
              section = "projects";
              gap = 1;
              padding = 1;
            }
            {
              pane = 2;
              section = "terminal";
              cmd = "colorscript -e square";
              height = 5;
              padding = 2;
            }
            {
              pane = 2;
              icon = " ";
              desc = "Browse Repo";
              padding = 1;
              key = "b";
              action.__raw = ''
                function()
                  Snacks.gitbrowse()
                end'';
            }
            {
              __raw = ''
                function()
                  local in_git = Snacks.git.get_root() ~= nil
                  local cmds = {
                    ${lib.optionalString showGitHub ''
                      {
                        title = "Notifications",
                        cmd = { "gh", "api", "notifications?all=true&per_page=5", "--jq",
                          '.[] | .repository.full_name + ": " + .subject.title' },
                        action = function()
                          vim.ui.open("https://github.com/notifications")
                        end,
                        key = "N",
                        icon = " ",
                        height = 5,
                        enabled = true,
                      },
                      {
                        title = "Open Issues",
                        cmd = "gh issue list -L 3",
                        key = "i",
                        action = function()
                          vim.fn.jobstart("gh issue list --web", { detach = true })
                        end,
                        icon = " ",
                        height = 7,
                      },
                      {
                        icon = " ",
                        title = "Open PRs",
                        cmd = "gh pr list -L 3",
                        key = "p",
                        action = function()
                          vim.fn.jobstart("gh pr list --web", { detach = true })
                        end,
                        height = 7,
                      },
                    ''}
                    {
                      icon = " ",
                      title = "Git Status",
                      cmd = "git --no-pager diff --stat -B -M -C",
                      height = 10,
                    },
                  }
                  return vim.tbl_map(function(cmd)
                    return vim.tbl_extend("force", {
                      pane = 2,
                      section = "terminal",
                      enabled = in_git,
                      padding = 1,
                      ttl = 5 * 60,
                      indent = 3,
                    }, cmd)
                  end, cmds)
                end
              '';
            }
            (lib.mkIf config.plugins.lazy.enable { section = "startup"; })
          ];
        };
      };
    };
  };
}
