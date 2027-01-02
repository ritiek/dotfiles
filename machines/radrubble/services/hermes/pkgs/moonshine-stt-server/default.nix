{
  lib,
  stdenv,
  python3,
  python3Packages,
  fetchurl,
  autoPatchelfHook,
  zlib,
  ffmpeg,
  makeWrapper,
}:

let
  # moonshine-voice 0.1.6 — manylinux_2_34 aarch64 wheel.
  # Contains libmoonshine.so (ONNX Runtime-based native library) which
  # autoPatchelfHook rewrites so the .so finds libstdc++ and libz at their
  # Nix store paths (no LD_LIBRARY_PATH needed at runtime).
  moonshine-voice = python3Packages.buildPythonPackage rec {
    pname   = "moonshine-voice";
    version = "0.1.6";
    format  = "wheel";

    src = fetchurl {
      url    = "https://files.pythonhosted.org/packages/83/88/c2088ad66599aa81db816a4c0f1d25d00d40d1d9781c76a132990a86bedd/moonshine_voice-0.1.6-py3-none-manylinux_2_34_aarch64.whl";
      sha256 = "1zli512hr87z81l8ma1c9jhr49lgdhdcy98wd3j7h60zlqndigs1";
    };

    nativeBuildInputs = [ autoPatchelfHook ];

    # libstdc++ for libmoonshine.so; zlib for ONNX Runtime inside the wheel.
    buildInputs = [ stdenv.cc.cc.lib zlib ];

    propagatedBuildInputs = with python3Packages; [
      filelock
      google-crc32c
      numpy
      platformdirs
      requests
      sounddevice
      tqdm
    ];

    # Binary wheel — no Python build step, no test suite to run.
    doCheck = false;

    meta = {
      description = "Fast, accurate, on-device AI library for voice applications (Moonshine)";
      homepage    = "https://github.com/moonshine-ai/moonshine";
      license     = lib.licenses.mit;
      platforms   = [ "aarch64-linux" ];
    };
  };

  pythonEnv = python3.withPackages (ps: [
    moonshine-voice
    ps.fastapi
    ps.uvicorn
    ps.python-multipart
    ps.numpy
  ]);

in
stdenv.mkDerivation {
  pname   = "moonshine-stt-server";
  version = "1.0.0";

  src = ./.;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    install -Dm644 server.py $out/lib/moonshine-stt-server/server.py
    makeWrapper ${pythonEnv}/bin/python $out/bin/moonshine-stt-server \
      --add-flags "$out/lib/moonshine-stt-server/server.py" \
      --prefix PATH : ${lib.makeBinPath [ ffmpeg ]}
    runHook postInstall
  '';

  meta = {
    description = "OpenAI-compatible /v1/audio/transcriptions server backed by Moonshine TINY";
    license     = lib.licenses.mit;
    platforms   = [ "aarch64-linux" ];
    mainProgram = "moonshine-stt-server";
  };
}
