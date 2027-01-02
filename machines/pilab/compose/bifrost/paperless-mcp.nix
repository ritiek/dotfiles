# Built ahead of time: under `npx -y` the first start downloads the package,
# which on the Pi outlasts Bifrost's fixed MCP connection timeout.
{ buildNpmPackage, fetchFromGitHub }:

buildNpmPackage rec {
  pname = "paperless-mcp";
  version = "2.3.1";

  src = fetchFromGitHub {
    owner = "baruchiro";
    repo = "paperless-mcp";
    tag = "v${version}";
    hash = "sha256-CR+H9OOyTiY9HEi/5sRLxQeHeii9//6Hr1sMJPKCefI=";
  };

  npmDepsHash = "sha256-dwxhJEvh4q5zMT+oerrXPu7jicOTwzKyWUhrsJyVi9g=";

  # prepack also builds a Claude Desktop extension, which needs a network fetch.
  npmPackFlags = [ "--ignore-scripts" ];

  meta.mainProgram = "paperless-mcp";
}
