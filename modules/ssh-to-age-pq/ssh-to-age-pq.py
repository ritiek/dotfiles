"""Print the post-quantum age identity derived from an ssh-mldsa44-ed25519 private key.

ssh-to-age only converts Ed25519 keys. Usage: ssh-to-age-pq KEY_FILE
The public key for .sops.yaml: ssh-to-age-pq KEY_FILE | age-keygen -y
"""
import base64
import hashlib
import hmac
import sys

MAGIC = b"openssh-key-v1\0"
KEY_TYPE = b"ssh-mldsa44-ed25519"
HRP = "age-secret-key-pq-"
BECH32 = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"


def read_string(buf, pos):
    end = pos + 4 + int.from_bytes(buf[pos:pos + 4], "big")
    if pos + 4 > len(buf) or end > len(buf):
        raise ValueError("truncated key")
    return buf[pos + 4:end], end


def private_seeds(pem):
    """The 64 secret bytes of the key: the ML-DSA-44 seed, then the Ed25519 seed."""
    lines = [line.strip() for line in pem.strip().splitlines()]
    if lines[:1] != ["-----BEGIN OPENSSH PRIVATE KEY-----"]:
        raise ValueError("not an OpenSSH private key")
    blob = base64.b64decode("".join(lines[1:-1]))
    if not blob.startswith(MAGIC):
        raise ValueError("not an OpenSSH private key")
    cipher, pos = read_string(blob, len(MAGIC))
    if cipher != b"none":
        raise ValueError("the key has a passphrase")
    _, pos = read_string(blob, pos)  # KDF name
    _, pos = read_string(blob, pos)  # KDF options
    _, pos = read_string(blob, pos + 4)  # number of keys, public key
    private, _ = read_string(blob, pos)
    key_type, pos = read_string(private, 8)  # after two check numbers
    if key_type != KEY_TYPE:
        raise ValueError(f"need an {KEY_TYPE.decode()} key, got {key_type.decode()}")
    _, pos = read_string(private, pos)  # public key
    seeds, _ = read_string(private, pos)
    if len(seeds) != 64:
        raise ValueError("unexpected private key length")
    return seeds


def bech32(hrp, data):
    bits = "".join(f"{byte:08b}" for byte in data)
    bits += "0" * (-len(bits) % 5)
    words = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    check = 1
    for value in [ord(c) >> 5 for c in hrp] + [0] + [ord(c) & 31 for c in hrp] + words + [0] * 6:
        top = check >> 25
        check = (check & 0x1FFFFFF) << 5 ^ value
        for i, gen in enumerate((0x3B6A57B2, 0x26508E6D, 0x1EA119FA, 0x3D4233DD, 0x2A1462B3)):
            check ^= gen if top >> i & 1 else 0
    check ^= 1
    words += [check >> 5 * (5 - i) & 31 for i in range(6)]
    return hrp + "1" + "".join(BECH32[word] for word in words)


def age_identity(seeds):
    # HKDF-SHA256. Never change this: every machine's sops key would change with it.
    prk = hmac.new(b"ssh-to-age-pq", seeds, hashlib.sha256).digest()
    seed = hmac.new(prk, b"age mlkem768x25519 identity\x01", hashlib.sha256).digest()
    return bech32(HRP, seed).upper()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    try:
        with open(sys.argv[1]) as key_file:
            print(age_identity(private_seeds(key_file.read())))
    except (OSError, ValueError) as error:
        sys.exit(f"ssh-to-age-pq: {sys.argv[1]}: {error}")
