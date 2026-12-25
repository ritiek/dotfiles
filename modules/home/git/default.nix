{ pkgs, config, lib, ... }:
{
  home.file.allowed_signers = {
    source =  ./allowed_signers;
    target = "${config.home.homeDirectory}/.ssh/allowed_signers";
  };

  programs.git = {
    enable = true;
    signing.format = if config.services.gpg-agent.enableSshSupport then "ssh" else "openpgp";
    settings = {
      user = {
        name = "Ritiek Malhotra";
        email = "ritiekmalhotra123@gmail.com";
        signingkey = lib.mkIf config.services.gpg-agent.enableSshSupport "ECAA33C16AE3563A";
      };

      init.defaultBranch = "main";
      core.editor = "nvim";

      commit.gpgsign = true;
      tag.gpgsign = true;

      gpg.format = lib.mkIf (!config.services.gpg-agent.enableSshSupport) "ssh";
      # https://keys.openpgp.org/vks/v1/by-fingerprint/66FF60997B04845FF4C0CB4FEB6FC9F9FC964257
      # $ gpg --recv-keys 66FF60997B04845FF4C0CB4FEB6FC9F9FC964257
      gpg.ssh.allowedSignersFile = "~/.ssh/allowed_signers";
      # First key in the agent that GitHub can verify: it doesn't support ML-DSA yet.
      gpg.ssh.defaultKeyCommand = "sh -c 'echo key::$(ssh-add -L | grep -v -m1 ^ssh-mldsa)'";
    };

    includes = [
      {
        condition = "gitdir:/etc/nixos/";
        contents = {
          pull.rebase = true;
        };
      }
    ];
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      decorations = {
        commit-decoration-style = "bold yellow box ul";
        file-style = "bold yellow ul";
        file-decoration-style = "none";
      };
      features = "line-numbers decorations";
      whitespace-error-style = "22 reverse";
      plus-color = "#012800";
      minus-color = "#340001";
      syntax-theme = "Monokai Extended";
      # diff-so-fancy = true;
    };
  };
}
