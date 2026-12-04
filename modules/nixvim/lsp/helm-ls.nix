{ config, ... }:
{
  lsp = {
    # helm-ls documentation
    # See: https://github.com/mrjosh/helm-ls
    servers = {
      helm_ls.enable = true;
    };
  };

  plugins = {
    helm = {
      enable = config.lsp.servers.helm_ls.enable;
    };
  };
}
