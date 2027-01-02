{ runCommand, python3Minimal, age }:

runCommand "ssh-to-age-pq" {
  nativeBuildInputs = [ age python3Minimal ];
  meta.mainProgram = "ssh-to-age-pq";
} ''
  mkdir -p $out/bin
  # -B: run as root on a writable store (mishy), it left .pyc files there and broke the path's hash.
  { echo "#!${python3Minimal}/bin/python3 -IB"; cat ${./ssh-to-age-pq.py}; } > $out/bin/ssh-to-age-pq
  chmod +x $out/bin/ssh-to-age-pq

  # From nativeBuildInputs, since the shebang's python can't run here when cross compiling.
  python3 ${./test.py} $out/bin/ssh-to-age-pq > identity
  # age accepts it, and it's a post-quantum key.
  age-keygen -y identity | grep -q '^age1pq1'
''
