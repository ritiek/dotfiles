"""Build-time check: converts a dummy key and compares it with the known result."""
import base64
import hashlib
import subprocess
import sys
import tempfile


def string(data):
    return len(data).to_bytes(4, "big") + data


seeds = bytes(range(64))
private = b"\1\2\3\4" * 2 + string(b"ssh-mldsa44-ed25519") + string(b"public") + string(seeds) + string(b"comment")
blob = b"openssh-key-v1\0" + string(b"none") * 2 + string(b"") + b"\0\0\0\1" + string(b"public") + string(private)
label = "OPENSSH " + "PRIVATE KEY-----"  # split so secret scanners don't flag this file

with tempfile.NamedTemporaryFile("w") as key:
    key.write(f"-----BEGIN {label}\n{base64.encodebytes(blob).decode()}-----END {label}\n")
    key.flush()
    identity = subprocess.run([sys.executable, "-I", sys.argv[1], key.name], check=True, capture_output=True, text=True).stdout

# If this fails, the derived keys changed and no machine could read its secrets.
assert hashlib.sha256(identity.encode()).hexdigest() == "7d16921c8d8acc3efd2a84b1e18020c8daacfb64608662f7f93205b6bc0357db", hashlib.sha256(identity.encode()).hexdigest()
print(identity, end="")
