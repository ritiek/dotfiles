{ ... }:
{
  # Keep the journal in RAM (/run/log/journal) on every machine but airbook: journald's
  # own writes wear out the NVMes and SD cards. Logs don't survive a reboot.
  services.journald.settings.Journal = {
    Storage = "volatile";
    RuntimeMaxUse = "16M";
  };
}
