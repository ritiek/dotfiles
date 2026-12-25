# Slack publishes no aarch64-linux build. This is nixpkgs' x86_64 package with its Electron
# and native modules swapped for aarch64 ones, Slack's own JS (app.asar) is all there.
{ pkgs }:
let
  electron = pkgs.electron_45-bin;

  npm = name: version: hash: pkgs.fetchzip {
    url = "https://registry.npmjs.org/${name}/-/${name}-${version}.tgz";
    inherit hash;
  };
  # Slack's private fork is 2.2.3, this is the closest public version.
  native-keymap = npm "native-keymap" "2.2.2" "sha256-4yyRGk3dcMX7+BGBLW5hN5AidDVKj5HQbYZqn7pYCHI=";
  electron-native-auth = npm "electron-native-auth" "0.1.1" "sha256-iMrlSWM1j+BUiA7bnJ4GPK8pzXqpKMAUtEHY4ZXRR0k=";
  file-handler-info = npm "file-handler-info" "0.2.1" "sha256-AxmMAWIoCiPIxdJJJ/Tu1oI2XWrIkoRx4bL2M44BYpA=";
  node-addon-api = npm "node-addon-api" "5.1.0" "sha256-tVT8YwNAZYM77s3DjxagbZZi84mTZMY66w6/rWDsk1g=";

  # Closed source, but Slack hosts an aarch64 build.
  utilsVersion = "1.27.0";
  slack-desktop-utils = pkgs.fetchzip {
    url = "https://slack-desktop-native-prebuilds.s3.amazonaws.com/slackdesktoputils-v${utilsVersion}-napi-v8-linux-arm64.tar.gz";
    hash = "sha256-Yu7McY07ctcpy7eqFFSYvTnCmf/vJghmJMaaZdK3RS8=";
  };
in
pkgs.slack.overrideAttrs (old: {
  buildInputs = old.buildInputs ++ [ pkgs.libx11 pkgs.libxkbfile ];

  postInstall = ''
    app=$out/lib/slack
    modules=$app/resources/app.asar.unpacked/node_modules

    # A nixpkgs bump of Slack can need newer versions of these two.
    if [[ $(cat $app/version) != ${pkgs.lib.versions.major electron.version}.* ]]; then
      echo "Slack now bundles Electron $(cat $app/version), update electron in modules/slack.nix"
      exit 1
    fi
    asar extract-file $app/resources/app.asar node_modules/@tinyspeck/slack-desktop-utils/package.json
    if ! grep -q '"version": "${utilsVersion}"' package.json; then
      echo "Slack now bundles slack-desktop-utils $(grep '"version"' package.json), update utilsVersion in modules/slack.nix"
      exit 1
    fi

    find $app -mindepth 1 -maxdepth 1 ! -name resources -exec rm -r {} +
    for file in ${electron.dist}/*; do
      case $(basename $file) in
        resources) ;;
        # Copied, as Electron looks for resources next to the real path of its binary.
        electron) cp $file $app/slack ;;
        *) ln -s $file $app/ ;;
      esac
    done

    build() {
      $CXX -std=c++20 -O2 -shared -fPIC -I${electron.headers}/include/node "$@"
    }
    build -DNODE_GYP_MODULE_NAME=keymapping \
      ${native-keymap}/src/{string_conversion,keymapping,keyboard_x}.cc \
      ${native-keymap}/deps/chromium/x/keysym_to_unicode.cc -lX11 -lxkbfile \
      -o $modules/@tinyspeck/native-keymap/build/Release/keymapping.node
    addon=(-I${node-addon-api} -DNAPI_DISABLE_CPP_EXCEPTIONS -DNODE_ADDON_API_ENABLE_MAYBE)
    build "''${addon[@]}" -DNODE_GYP_MODULE_NAME=electron_native_auth \
      ${electron-native-auth}/src/addon_none.cc \
      -o $modules/electron-native-auth/build/Release/electron_native_auth.node
    build "''${addon[@]}" -DNODE_GYP_MODULE_NAME=file_handler_info \
      ${file-handler-info}/src/{addon,impl_none}.cc \
      -o $modules/file-handler-info/build/Release/file_handler_info.node

    utils=$modules/@tinyspeck/slack-desktop-utils/lib/binding/napi-v8/slackdesktoputils.node
    install -m755 ${slack-desktop-utils}/slackdesktoputils.node $utils
    patchelf --set-rpath $rpath $utils

    # These only do something on macOS or Windows, but still get loaded.
    echo 'void *napi_register_module_v1(void *env, void *exports) { return exports; }' > stub.c
    $CC -shared -fPIC stub.c -o stub.node
    for module in cf-prefs/build/Release/cf-prefs registry-js/build/Release/registry \
      windows-focus-assist/build/Release/focusassist macos-notification-state/build/Release/notificationstate; do
      install -m755 stub.node $modules/$module.node
    done

    if find $app -type f \( -name '*.node' -o -name '*.so*' -o -name slack \) -exec readelf -h {} + | grep X86-64; then
      echo "x86_64 binaries left over, Slack bundles a new native module"
      exit 1
    fi
  '';

  meta = old.meta // { platforms = [ "aarch64-linux" ]; };
})
