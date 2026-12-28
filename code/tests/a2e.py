# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Compare one binary NIL edition on the Linux VM and A2E's direct ANPG path."""
from hashlib import sha256
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat


KIT = Path(__file__).resolve().parents[2]
A2E = Path(os.getenv("A2E_ROOT", KIT.parent / "exec-anomalous-linux-a2eruntime")).resolve()
FISSION = Path(os.getenv("FISSION_ROOT", KIT.parent / "exec-anomalous-reliquary-fission")).resolve()
SDK = Path(os.getenv("NIL_SDK", KIT / ".execute/toolchain/nil-sdk/bin")).resolve()


def run(work):
    if not (A2E / "a2e/package.py").is_file() or not (FISSION / "code/fission.ny").is_file():
        raise SystemExit("Set A2E_ROOT and FISSION_ROOT to trusted development checkouts.")
    sys.path.insert(0, str(A2E))
    from a2e import package, reliquary
    from a2e.inspect_nil import inspect_edition

    # Keep even the development key in memory only. Use A2E's own packager
    # and verifier. Its experimental format requires two Antimatter roles.
    key = Ed25519PrivateKey.generate()
    public = key.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw)
    (work / "bin").mkdir()
    (work / "libexec").mkdir()
    (work / "libexec/reliquary.pub").write_bytes(public)
    shutil.copyfile(reliquary.__file__, work / "a2e")
    for path in (KIT / "code/tests/a2e.ny", FISSION / "code/fission.ny"):
        shutil.copyfile(path, work / path.name)
    shutil.copyfile(KIT / "code/anomalous.warrant/open.ny", work / "warrant.ny")
    shutil.copyfile(KIT / "code/anomalous.desk/open.ny", work / "desk.ny")
    edition = work / "check.nil"
    subprocess.run([SDK / "nilcompiler", "-q", "--no-bundle", "--emit-binary-nil",
                    "-I", SDK, "-o", edition, "a2e.ny", "fission.ny", "warrant.ny", "desk.ny"],
                   cwd=work, check=True, timeout=90)
    reference = subprocess.run([SDK / "nilinterpreter", "--strict-bounds", "--no-ai", edition],
                               cwd=work, check=True, timeout=30, stdout=subprocess.PIPE)
    raw = edition.read_bytes()
    packed = package.compress(raw)
    # Test-only envelope. Do not install or start either application role.
    files = {reliquary.DATA + "icon.png": b"test", reliquary.DATA + "release-version": b"test",
             reliquary.DATA + "renderer/index.html": b"test"}
    report = {
        "schema": "a2e.antimatter.v1", "delivery": "ANPG v1, int 0xf4, LZ4 block",
        "execution": "linux-hosted-nil", "native_anomalous_execution": False, "roles": {},
        "runtime": {name: reliquary.digest(b"test") for name in reliquary.RUNTIME},
        "renderer": {"index.html": reliquary.digest(b"test")},
    }
    records = bytearray()
    for role in reliquary.ROLES:
        records.extend(struct.pack("<QQ32s32s", len(packed), len(raw),
                                   sha256(packed).digest(), sha256(raw).digest()))
        files[reliquary.DATA + role + ".anpg"] = package.descriptor(role, len(packed))
        files[reliquary.DATA + role + ".nil.lz4"] = packed
        report["roles"][role] = dict(inspect_edition(raw), packed_bytes=len(packed),
                                     packed_sha256=reliquary.digest(packed))
    with tempfile.TemporaryDirectory(dir=work) as scratch:
        report["image_sha256"] = package.build_loader(work, Path(scratch), records)
        package.build_loader(work, Path(scratch), records, vm=True)
    files[reliquary.ENTRY] = (work / reliquary.ENTRY).read_bytes()
    bundle = reliquary.encode(files, report, key, public)
    receipt, _, _ = reliquary.admit(bundle, public)
    archive = work / "test.re"
    archive.write_bytes(bundle)

    def invoke(*args, check=True):
        return subprocess.run(
            [sys.executable, "-B", work / "a2e", *args],
            cwd=work, env={"PATH": os.defpath, "HOME": str(work), "TMPDIR": str(work)},
            text=True, stdout=subprocess.PIPE, stderr=None if check else subprocess.PIPE,
            check=check, timeout=30,
        )

    # Check the public receipt against our own inputs before executing. The
    # signed test envelope uses Antimatter's existing two-role profile.
    identity = json.loads(invoke("inspect", archive).stdout)
    if (identity["event"] != "reliquary.admitted" or identity["executed"] is not False
            or identity["application"] != "antimatter-next" or identity["profile"] != "A2E1"
            or identity["architecture"] != "x86_64" or identity["abi"] != "ANPG-v1"
            or identity["signature"] != "Ed25519" or identity["native_anomalous_execution"] is not False
            or identity["sha256"] != sha256(bundle).hexdigest()
            or identity["key_sha256"] != sha256(public).hexdigest()
            or identity["image_sha256"] != sha256(files[reliquary.ENTRY]).hexdigest()
            or identity["roles"] != {role: sha256(raw).hexdigest() for role in ("server", "desktop")}
            or identity["grants"] != ["edition_read"]):
        raise RuntimeError("Unexpected A2E identity or authority")
    # Edition reads alone cannot activate optional Linux host services.
    refused = invoke("probe", archive, "server", "fresh", check=False)
    if refused.returncode != 1 or refused.stdout or "no Linux probe policy" not in refused.stderr:
        raise RuntimeError("A2E did not refuse an unapproved Linux probe")
    print("Verified A2E identity, read-only grant and Linux probe refusal")
    for role in reliquary.ROLES:
        process = invoke("call", archive, role, "main")
        result = json.loads(process.stdout)
        if (result["event"] != "nil.executed" or result["execution"] != "anpg-native-nil"
                or result["role"] != role or result["function"] != "main"
                or result["sha256"] != sha256(raw).hexdigest()
                or result["reliquary_sha256"] != receipt["sha256"]
                or type(result["value"]) is not int or result["value"] != reference.returncode
                or result["stdout"].encode() != reference.stdout or result["reads"] < 1):
            raise RuntimeError("A2E result differs from the signed edition or reference VM")
        print(f"A2E {role} matched Fission transitions, desk context, typed wires, search, shortcuts and warrant policy on {result['sha256']}")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="dimension-a2e-") as directory:
        run(Path(directory))
