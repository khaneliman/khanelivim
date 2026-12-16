{ config, lib, ... }:
{
  options.khanelivim.git = {
    # keep-sorted start block=yes newline_separated=yes
    diffViewer = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "codediff"
          "diffview"
          "hunk"
          "mini-diff"
          "unified"
        ]
      );
      default = "codediff";
      description = "Diff viewer plugin to use";
    };

    integrations = lib.mkOption {
      type = lib.types.listOf (
        lib.types.enum [
          "codediff"
          "git-conflict"
          "git-worktree"
          "gitsigns"
          "guh"
          "hunk"
          "native-difftool"
          "octo"
          "resolve"
          "snacks-gh"
          "snacks-gitbrowse"
          "snacks-lazygit"
          "unified"
        ]
      );
      default = [
        "gitsigns"
        "guh"
        "hunk"
        "native-difftool"
        "octo"
        "snacks-gh"
        "snacks-gitbrowse"
        "snacks-lazygit"
        "git-worktree"
        "resolve"
        "unified"
      ];
      apply =
        integrations:
        if config.khanelivim.integrations.accountBacked.enable then
          integrations
        else
          lib.subtractLists [ "guh" "octo" "snacks-gh" ] integrations;
      description = "Git integration plugins to enable (complementary)";
    };
    #keep-sorted end
  };
}
