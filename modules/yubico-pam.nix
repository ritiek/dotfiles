{ lib, pkgs, ... }:
let
  # FIXME: Hardcoding my username for now. There should be a better way I guess.
  username = "ritiek";
in
{
  sops.secrets."u2f_keys" = {
    owner = username;
    path = "/home/${username}/.config/Yubico/u2f_keys";
  };

  environment.systemPackages = with pkgs; [ pam_u2f ];

  environment.etc."ssh/sudo_keys.d/${username}" = {
    # A copy, not a symlink: the PAM module rejects the group-writable /nix/store.
    mode = "0444";
    text = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIC8R2qe15XyGUVQSHlPsDg6lE9ekfoB+qRA6jjw9pXD5\n";
  };

  users.users.${username}.extraGroups = lib.mkAfter [ "plugdev" ];

  security = {
    sudo.wheelNeedsPassword = true;
    sudo-rs.wheelNeedsPassword = true;

    pam.sshAgentAuth = {
      enable = true;
      # shortcut: still ed25519, which no longer logs in over SSH. Switch to pam_rssh once
      # a release supports ssh-mldsa44-ed25519 (1.2.1 doesn't).
      authorizedKeysFiles = [ "/etc/ssh/sudo_keys.d/%u" ];
    };

    pam.services = {
      login = {
        u2fAuth = true;
        # sshAgentAuth = true;
        # rssh = true;
      };
      sudo = {
        u2fAuth = true;
        # sshAgentAuth = true;
        # rssh = true;
      };
      su = {
        u2fAuth = true;
        # sshAgentAuth = true;
        # rssh = true;
      };
      polkit-1 = {
        u2fAuth = true;
        # sshAgentAuth = true;
        # rssh = true;
      };
      hyprlock = {
        u2fAuth = true;
        # sshAgentAuth = true;
        # rssh = true;
      };
    };

    pam.yubico = {
      enable = true;
      debug = true;
      mode = "challenge-response";
      control = "sufficient";
      id = [ "30084843" ];
    };
  };

  services.udev.extraRules = ''
    # Yubikey 5 NFC
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1050", ATTRS{idProduct}=="0407", MODE="0664", GROUP="plugdev"

    # Yubikey Security Key C
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1050", ATTRS{idProduct}=="0403", MODE="0664", GROUP="plugdev"

    # Yubikey Security Key A
    SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1050", ATTRS{idProduct}=="0402", MODE="0664", GROUP="plugdev"
  '';
}
