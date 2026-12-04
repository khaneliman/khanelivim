{ config, ... }:
{
  lsp = {
    # ccls documentation
    # See: https://github.com/MaskRay/ccls
    servers = {
      ccls = {
        enable = config.khanelivim.lsp.cpp == "ccls";

        config.init_options.compilationDatabaseDirectory = "build";
      };
    };
  };
}
