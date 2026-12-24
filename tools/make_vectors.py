#!/usr/bin/env python3
"""Makes test/support/stc2_vectors.json with the reference client of the firmware
repository, which shares no code with this app.

  tools/make_vectors.py ../bavartec_stc_esp8266
"""
import json, os, sys

sys.path.insert(0, os.path.join(sys.argv[1], "tools"))
sys.dont_write_bytecode = True

from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey
from stc_client import form, message_key, pair_key, public, seal_request

seed_app, seed_dev = bytes(range(1, 33)), bytes(range(101, 133))
app, dev = (X25519PrivateKey.from_private_bytes(s) for s in (seed_app, seed_dev))
key, confirm = pair_key(app, public(dev), public(app), public(dev))
n, c = bytes(range(16)), bytes(range(200, 216))
fields = {"ssid": "Café & Söhne", "pass": "a+b=c&d%20 \"é€"}
header, body = seal_request(key, 2, n, c, "/config/wifi", form(fields).encode())
aead, iv = message_key(key, n, c, b"stc2-res")

vectors = {
    "seedApp": seed_app.hex(), "pubApp": public(app).hex(), "pubDev": public(dev).hex(),
    "confirm": confirm.hex(), "key": key.hex(), "slot": 2,
    "nonce": n.hex(), "client": c.hex(), "path": "/config/wifi", "form": form(fields), "fields": fields,
    "authorization": header, "body": body,
    "status": 200, "text": "n=1&s0=Caf%C3%A9",
    "reply": "200:" + aead.encrypt(iv, b"n=1&s0=Caf%C3%A9", b"200").hex(),
}

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../test/support/stc2_vectors.json")

with open(out, "w") as f:
    json.dump(vectors, f, indent=2, ensure_ascii=False)
    f.write("\n")
