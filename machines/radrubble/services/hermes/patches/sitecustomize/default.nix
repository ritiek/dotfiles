# sitecustomize.py for hermes: on PYTHONPATH so it runs at interpreter
# startup (detail-auto overlay loader, context-limit guard).
{ pkgs, src }:

pkgs.runCommand "hermes-sitecustomize" { nativeBuildInputs = [ pkgs.python314 ]; } ''
  mkdir -p "$out"
  cp ${./sitecustomize.py} "$out/sitecustomize.py"

  # Breaks the build when hermes moves the code the guard patches: an overflow must learn
  # the window the provider states, never a number from the request echoed after it.
  PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$out:${src}" python3 - <<'EOF'
  from agent.compaction.policy import CompactionPolicy
  from agent.compaction.session import CompactionSession

  def window(message):
      error = f"Error code: 400 - {{'message': '{message}', 'extra_fields': {{'raw_request': 'max 180000'}}}}"
      session = CompactionSession(CompactionPolicy.from_config(None, 1_000_000))
      return session.on_overflow(error, 900_000, now_monotonic=1.0, now_wall=1.0)[0].context_length

  assert window("prompt is too long") == 1_000_000
  assert window("maximum context length is 200000 tokens") == 200_000
  EOF
''
