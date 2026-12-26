# Local Bifrost address for the laptops (modules/home/opencode): straight to pilab
# while the tailnet is up, through the public clawsiecats vhost otherwise.
{ ... }:
{
  services.haproxy = {
    enable = true;
    # IPs, not names: Tailscale's DNS goes away together with the tailnet. The
    # tailnet check only opens a connection, as pilab can be too busy for /health
    # and a failed check cuts running replies. The key goes there unencrypted, so
    # it is tied to tailscale0: other networks use 100.64.0.0/10 too.
    config = ''
      defaults
        mode http
        # Retry until the check below notices a lost tailnet and the backup takes over.
        retries 15
        option redispatch 1
        timeout connect 4s
        timeout check 4s
        timeout client 1h
        timeout server 1h
        timeout tunnel 1h

      listen bifrost
        bind 127.0.0.1:3639
        http-request set-header Host bifrost.clawsiecats.omg.lol
        server tailnet 100.64.0.2:3639 source 0.0.0.0 interface tailscale0 check inter 3s fastinter 1s fall 3 rise 2 on-marked-down shutdown-sessions
        server public 31.56.178.40:443 backup ssl verify required ca-file /etc/ssl/certs/ca-bundle.crt sni str(bifrost.clawsiecats.omg.lol) alpn http/1.1
    '';
  };
}
