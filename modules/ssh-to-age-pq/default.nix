{ runCommand, python3Minimal, age }:

runCommand "ssh-to-age-pq" {
  nativeBuildInputs = [ age ];
  meta.mainProgram = "ssh-to-age-pq";
} ''
  mkdir -p $out/bin
  { echo "#!${python3Minimal}/bin/python3 -I"; cat ${./ssh-to-age-pq.py}; } > $out/bin/ssh-to-age-pq
  chmod +x $out/bin/ssh-to-age-pq

  ${python3Minimal}/bin/python3 ${./test.py} $out/bin/ssh-to-age-pq > identity
  # age accepts it, and it's a post-quantum key.
  age-keygen -y identity | grep -q '^age1pq1'
''
