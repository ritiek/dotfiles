# Patch for hermes-agent: add detail: "auto" to image_url blocks.
# Without it, providers tokenize images at full resolution — 25-60x more image
# tokens than necessary.  https://github.com/NousResearch/hermes-agent/issues/13065
#
# Patches (one line each):
#   - agent/image_routing.py:  build_native_content_parts()
#   - tools/computer_use/tool.py: screenshot capture
#   - tools/vision_tools.py: _build_native_vision_tool_result()
#     (this is the local-image-file path: vision_analyze base64-embeds the file
#      and hands the pixels to the main model natively)
#
# The overlay modules are generated from the locked hermes-agent source, so
# they always match the installed hermes; --replace-fail breaks the build when
# upstream moves an injection point.
#
# Loaded via MetaPathFinder in sitecustomize.py (patches/sitecustomize/), keyed off
# the HERMES_DETAIL_AUTO_OVERLAY_DIR env var set in the service definition.
{ pkgs, src }:

pkgs.runCommand "hermes-detail-auto-patch" { } ''
  mkdir -p "$out/agent" "$out/tools/computer_use"
  substitute ${src}/agent/image_routing.py "$out/agent/image_routing.py" \
    --replace-fail '{"type": "image_url", "image_url": {"url": u}}' \
                   '{"type": "image_url", "image_url": {"url": u, "detail": "auto"}}'
  substitute ${src}/tools/computer_use/tool.py "$out/tools/computer_use/tool.py" \
    --replace-fail ';base64,{cap.png_b64}"}}' \
                   ';base64,{cap.png_b64}", "detail": "auto"}}'
  substitute ${src}/tools/vision_tools.py "$out/tools/vision_tools.py" \
    --replace-fail '{"type": "image_url", "image_url": {"url": image_data_url}}' \
                   '{"type": "image_url", "image_url": {"url": image_data_url, "detail": "auto"}}'
''
