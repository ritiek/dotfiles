# sitecustomize.py for hermes: on PYTHONPATH so it runs at interpreter
# startup (detail-auto overlay loader, context-limit guard).
{ pkgs, ... }:

pkgs.runCommand "hermes-sitecustomize" { } ''
  mkdir -p "$out"
  cp ${./sitecustomize.py} "$out/sitecustomize.py"
''
