"""
sitecustomize for the hermes-agent gateway, on PYTHONPATH so it runs at
interpreter startup: loads the detail-auto module overlay and guards
parse_context_limit_from_error against Bifrost's echoed request.
"""

import os
import sys


# Module overlay: inject patched modules from an overlay directory into
# sys.modules via a MetaPathFinder that rewrites the module spec's origin.  A
# simple sys.path prepend does not work because the venv packages have
# __init__.py (regular packages) which win over an overlay namespace package
# regardless of PYTHONPATH ordering.
try:
    from importlib.util import spec_from_file_location

    _OVERLAY_MODULES = {}

    # Detail-auto patch: add detail: "auto" to image_url blocks so providers
    # tokenize images at low detail instead of full resolution (25-60x fewer
    # image tokens).  https://github.com/NousResearch/hermes-agent/issues/13065
    _DETAIL_AUTO_DIR = os.environ.get("HERMES_DETAIL_AUTO_OVERLAY_DIR", "")
    if _DETAIL_AUTO_DIR and os.path.isdir(_DETAIL_AUTO_DIR):
        _OVERLAY_MODULES.update({
            "agent.image_routing": os.path.join(
                _DETAIL_AUTO_DIR, "agent", "image_routing.py"
            ),
            "tools.computer_use.tool": os.path.join(
                _DETAIL_AUTO_DIR, "tools", "computer_use", "tool.py"
            ),
            "tools.vision_tools": os.path.join(
                _DETAIL_AUTO_DIR, "tools", "vision_tools.py"
            ),
        })

    if _OVERLAY_MODULES:
        class _GatewayOverlayFinder:
            def find_spec(self, fullname, path=None, target=None):
                overlay_path = _OVERLAY_MODULES.get(fullname)
                if overlay_path and os.path.isfile(overlay_path):
                    return spec_from_file_location(fullname, overlay_path)
                return None

            def find_module(self, fullname, path=None):
                return None

        sys.meta_path.insert(0, _GatewayOverlayFinder())
except Exception as _exc:
    sys.stderr.write(f"[hermes-gateway-overlay] hook install failed: {_exc}\n")


# Provider-error context-limit guard.
# On overflow Hermes parses a context window out of str(api_error)
# (agent.model_metadata.parse_context_limit_from_error). Bifrost's
# responses_stream error body also carries the request it forwarded under
# extra_fields.raw_request, so that scan covered the conversation and tool
# schemas: the code tool's "max seconds ... max 1800" timeout description was
# read as the provider's window, shrinking a 200K window to 1,800 tokens. The
# history can't compress into 1,800, so the turn died and the gateway
# auto-reset the session (Applications room, 2026-12-04 and 2026-12-07).
# The provider's own message always precedes the echoed payload: drop the echo.
try:
    def _install_context_limit_guard() -> None:
        from importlib.util import find_spec as _find_spec

        _TARGET = "agent.model_metadata"
        _ECHO_KEYS = ("'raw_request'", '"raw_request"', "'raw_response'", '"raw_response"')

        class _ContextLimitGuardFinder:
            _patched = False

            def find_spec(self, fullname, path=None, target=None):
                if fullname != _TARGET or self._patched:
                    return None
                if self in sys.meta_path:
                    sys.meta_path.remove(self)
                try:
                    spec = _find_spec(fullname)
                finally:
                    if self not in sys.meta_path:
                        sys.meta_path.insert(0, self)
                if spec is None or spec.loader is None:
                    return None
                original_exec = getattr(spec.loader, "exec_module", None)
                if not callable(original_exec):
                    return None
                finder = self

                def patched_exec(module):
                    original_exec(module)
                    finder._patched = True
                    try:
                        _parse = module.parse_context_limit_from_error

                        def parse_context_limit_from_error(error_msg: str):
                            hay = error_msg.lower()
                            cut = len(error_msg)
                            for key in _ECHO_KEYS:
                                at = hay.find(key)
                                if 0 <= at < cut:
                                    cut = at
                            return _parse(error_msg[:cut])

                        # Self-check: an echoed request no longer parses, a quoted limit still does.
                        if (
                            parse_context_limit_from_error("'raw_request': 'max 1800'") is not None
                            or parse_context_limit_from_error("maximum context length is 32768") != 32768
                        ):
                            raise RuntimeError("context-limit guard self-check failed")
                        module.parse_context_limit_from_error = parse_context_limit_from_error
                    except Exception as exc:
                        sys.stderr.write(
                            f"[hermes-context-limit-guard] patch failed: "
                            f"{type(exc).__name__}: {exc}\n"
                        )

                spec.loader.exec_module = patched_exec
                return spec

        sys.meta_path.insert(0, _ContextLimitGuardFinder())

    _install_context_limit_guard()
except Exception as _exc:
    sys.stderr.write(f"[hermes-context-limit-guard] hook install failed: {_exc}\n")
