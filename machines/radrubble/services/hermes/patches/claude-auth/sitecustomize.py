"""
sitecustomize hook — Claude Code OAuth bypass for hermes-agent.
===============================================================

This file is placed on PYTHONPATH for the hermes-agent venv.  It runs once at
Python interpreter startup (before any user code) and hooks the import of
``agent.anthropic_adapter`` so that the billing bypass patch is applied
immediately after the module loads.

The companion ``anthropic_billing_bypass.py`` is found via the
``HERMES_PATCHES_DIR`` environment variable (set in the NixOS service config),
which points at the same store directory holding this file.

Vendored verbatim from hermes-claude-auth (kristianvast/hermes-claude-auth,
rev b7999195) ``sitecustomize_hook.py``.
"""
# hermes-claude-auth managed — do not remove this marker

from __future__ import annotations

import os
import sys

_PATCHES_DIR = os.environ.get(
    "HERMES_PATCHES_DIR",
    os.path.expanduser("~/.hermes/patches"),
)
_TARGET_MODULE = "agent.anthropic_adapter"

if os.path.isdir(_PATCHES_DIR) and _PATCHES_DIR not in sys.path:
    sys.path.insert(0, _PATCHES_DIR)


def _install_hook() -> None:
    try:
        from importlib.abc import MetaPathFinder
        from importlib.util import find_spec
    except ImportError:
        return

    class _ClaudeCodeBypassFinder(MetaPathFinder):
        _patched = False

        def find_spec(self, fullname, path=None, target=None):  # type: ignore[override]
            if fullname != _TARGET_MODULE or self._patched:
                return None

            # Temporarily remove ourselves to avoid recursion during find_spec.
            if self in sys.meta_path:
                sys.meta_path.remove(self)
            try:
                spec = find_spec(fullname)
            finally:
                if self not in sys.meta_path:
                    sys.meta_path.insert(0, self)

            if spec is None or spec.loader is None:
                return None

            original_exec = getattr(spec.loader, "exec_module", None)
            if not callable(original_exec):
                return None

            finder = self

            def patched_exec(module):  # type: ignore[no-untyped-def]
                original_exec(module)
                finder._patched = True
                try:
                    import anthropic_billing_bypass

                    anthropic_billing_bypass.apply_patches(module)
                except Exception as exc:
                    import traceback

                    sys.stderr.write(
                        f"[hermes-claude-auth] bypass failed: "
                        f"{type(exc).__name__}: {exc}\n"
                    )
                    traceback.print_exc(file=sys.stderr)

            spec.loader.exec_module = patched_exec  # type: ignore[attr-defined]
            return spec

    sys.meta_path.insert(0, _ClaudeCodeBypassFinder())


try:
    _install_hook()
except Exception as _exc:
    sys.stderr.write(f"[hermes-claude-auth] hook install failed: {_exc}\n")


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


# systemd user-scope probe fix for NixOS.
# hermes 0.21.0 dispatches restart-safe cron/background workers into a transient
# `systemd-run --user --scope`.  Before doing so it probes availability by running
# a hardcoded `/bin/true` inside such a scope (tools.process_registry
# `_systemd_run_user_scope_available`).  NixOS has no /bin/true (only /bin/sh), so
# the probe always fails, `_systemd_run_user_scope_available()` returns False, and
# every cron dispatch fails closed with
#   "systemd-run --user --scope is unavailable"
# (crons silently stop firing).  The real worker spawns wrap the actual command,
# not /bin/true, so ONLY the probe's sentinel path is wrong.  Patch
# `_systemd_scope_argv` to rewrite a trailing `/bin/true` to a resolvable `true`.
try:
    import shutil as _shutil

    def _install_systemd_true_fix() -> None:
        from importlib.util import find_spec as _find_spec

        _TARGET = "tools.process_registry"

        class _SystemdTrueFixFinder:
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
                        _true = _shutil.which("true") or "/run/current-system/sw/bin/true"
                        _orig_argv = module._systemd_scope_argv

                        def _fixed_argv(binary, unit_name, *argv):
                            argv = tuple(_true if a == "/bin/true" else a for a in argv)
                            return _orig_argv(binary, unit_name, *argv)

                        module._systemd_scope_argv = _fixed_argv
                    except Exception as exc:
                        sys.stderr.write(
                            f"[hermes-systemd-true-fix] patch failed: "
                            f"{type(exc).__name__}: {exc}\n"
                        )

                spec.loader.exec_module = patched_exec
                return spec

        sys.meta_path.insert(0, _SystemdTrueFixFinder())

    _install_systemd_true_fix()
except Exception as _exc:
    sys.stderr.write(f"[hermes-systemd-true-fix] hook install failed: {_exc}\n")


# Provider-error context-limit guard (local, not from hermes-claude-auth).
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


# Anchor 'cron' package before plugin adapters shadow it.
# Multiple plugin adapters (discord, raft, slack, telegram, whatsapp) each do
# sys.path.insert(0, <pkg>/plugins/) at module load time inside gateway.run.
# 'cron' is lazily imported, so by the time it first resolves, plugins/cron
# (which lacks scheduler_provider) wins over the real cron package in the venv.
# Pre-importing here anchors cron in sys.modules with the correct venv path.
try:
    import cron as _cron_anchor  # noqa: F401
    del _cron_anchor
except Exception:
    pass

# Pre-load libopus for discord.py voice channel support.
# ctypes.util.find_library("opus") returns None on NixOS, so we load explicitly.
try:
    import discord.opus as _discord_opus
    if not _discord_opus.is_loaded():
        _discord_opus.load_opus("/nix/store/ra5vs7g3r55qsnwrzk201929d8w8x44z-libopus-1.6.1/lib/libopus.so.0")
except Exception:
    pass
