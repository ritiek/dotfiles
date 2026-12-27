{ config, inputs, ... }:
let
  cache = import ../substituters.nix;
in
{
  imports = [ ../modules/ssh.nix ];

  # TODO: Increase tmpfs mount size on /nix/.rw-store

  # imports = [
  #   inputs.disko.nixosModules.disko
  # ];

  networking.hostName = "minimal";

  # Expand rw store a bit.

  # virtualisation.diskSize = 2 * 1024; # 2G

  # disko.devices.nodev = {
  #   "/nix/.rw-store" = {
  #     fsType = "tmpfs";
  #     mountOptions = [
  #       "size=2G"
  #       "mode=755"
  #     ];
  #   };
  # };

  # fileSystems."/nix/.rw-store" = {
  #   device = "none";
  #   fsType = "tmpfs";
  #   options = [
  #     "size=512M"
  #     "mode=755"
  #   ];
  # };

  system.nixos.variant_id = "installer";

  # Disable sudo as we've no non-root users.
  security.sudo.enable = false;

  users.mutableUsers = false;
  users.users.root.openssh.authorizedKeys.keys = config.sshPublicKeys.users.securityKeys ++ config.sshPublicKeys.users.legacyEd25519;

  services.openssh = {
    enable = true;
    startWhenNeeded = true;
    settings = {
      PermitRootLogin = "yes";
      PasswordAuthentication = false;
    };
  };

  powerManagement.cpuFreqGovernor = "performance";
  zramSwap = {
    enable = true;
    memoryPercent = 300;
  };

  nix.settings = {
    auto-optimise-store = true;
    inherit (cache)
      substituters
      trusted-public-keys;
  };

  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "24.05"; # Did you read the comment?
}
