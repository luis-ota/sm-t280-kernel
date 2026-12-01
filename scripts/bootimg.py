"""Inspect and rebuild the SM-T280 boot image (512-byte DHTB prefix + Android v0 header with QCDT dt.img).

Usage:
  uv run python -I scripts/bootimg.py info  BOOT.IMG
  uv run python -I scripts/bootimg.py unpack BOOT.IMG OUTDIR
  uv run python -I scripts/bootimg.py repack REFERENCE.IMG NEW_ZIMAGE NEW_DTIMG OUT.IMG

`repack` copies every header field, the DHTB prefix, the ramdisk and the padding scheme
from REFERENCE.IMG and only replaces the kernel (and dt.img).  The SHA-1 id is recomputed
the same way mkbootimg does (kernel, ramdisk, second, dt, each followed by its size).
"""

import hashlib
import json
import struct
import sys
from pathlib import Path

DHTB_SIZE = 512
HDR_FMT = "<8s10I16s512s32s1024s"
HDR_SIZE = struct.calcsize(HDR_FMT)
FIELDS = ("magic kernel_size kernel_addr ramdisk_size ramdisk_addr second_size second_addr "
          "tags_addr page_size dt_size unused name cmdline id extra_cmdline").split()
PARTITION_LIMIT = 16 * 1024 * 1024


def pages(size, page):
    return (size + page - 1) // page


def parse(data):
    if data[:4] != b"DHTB":
        raise SystemExit("missing DHTB prefix")
    prefix = data[:DHTB_SIZE]
    body = data[DHTB_SIZE:]
    hdr = dict(zip(FIELDS, struct.unpack_from(HDR_FMT, body, 0)))
    if hdr["magic"] != b"ANDROID!":
        raise SystemExit("missing ANDROID! magic after DHTB prefix")
    page = hdr["page_size"]
    off = page
    parts = {}
    for key in ("kernel", "ramdisk", "second", "dt"):
        size = hdr[f"{key}_size"]
        parts[key] = body[off:off + size]
        off += pages(size, page) * page
    return prefix, hdr, parts, off, body


def summary(path):
    data = Path(path).read_bytes()
    prefix, hdr, parts, end, body = parse(data)
    page = hdr["page_size"]
    return {
        "file": str(path),
        "file_size": len(data),
        "fits_16MiB_KERNEL": len(data) <= PARTITION_LIMIT,
        "sha256": hashlib.sha256(data).hexdigest(),
        "dhtb_prefix_sha256": hashlib.sha256(prefix).hexdigest(),
        "dhtb_prefix_nonzero_bytes_after_magic": sum(1 for b in prefix[4:] if b),
        "page_size": page,
        "kernel_addr": hex(hdr["kernel_addr"]),
        "ramdisk_addr": hex(hdr["ramdisk_addr"]),
        "second_addr": hex(hdr["second_addr"]),
        "tags_addr": hex(hdr["tags_addr"]),
        "kernel_size": hdr["kernel_size"],
        "ramdisk_size": hdr["ramdisk_size"],
        "second_size": hdr["second_size"],
        "dt_size": hdr["dt_size"],
        "unused": hdr["unused"],
        "name": hdr["name"].rstrip(b"\0").decode(),
        "cmdline": hdr["cmdline"].rstrip(b"\0").decode(),
        "extra_cmdline": hdr["extra_cmdline"].rstrip(b"\0").decode(),
        "id": hdr["id"].hex(),
        "id_recomputed": compute_id(hdr, parts).hex(),
        "payload_end_in_body": end,
        "trailing_bytes_after_payload": len(body) - end,
        "trailing_nonzero": sum(1 for b in body[end:] if b),
        "kernel_sha256": hashlib.sha256(parts["kernel"]).hexdigest(),
        "ramdisk_sha256": hashlib.sha256(parts["ramdisk"]).hexdigest(),
        "dt_sha256": hashlib.sha256(parts["dt"]).hexdigest(),
    }


def compute_id(hdr, parts):
    sha = hashlib.sha1()
    for key in ("kernel", "ramdisk", "second"):
        sha.update(parts[key])
        sha.update(struct.pack("<I", len(parts[key])))
    if parts["dt"]:
        sha.update(parts["dt"])
        sha.update(struct.pack("<I", len(parts["dt"])))
    return sha.digest().ljust(32, b"\0")


def repack(ref_path, kernel_path, dt_path, out_path):
    data = Path(ref_path).read_bytes()
    prefix, hdr, parts, end, body = parse(data)
    page = hdr["page_size"]
    parts = dict(parts)
    parts["kernel"] = Path(kernel_path).read_bytes()
    parts["dt"] = Path(dt_path).read_bytes()
    hdr = dict(hdr)
    hdr["kernel_size"] = len(parts["kernel"])
    hdr["dt_size"] = len(parts["dt"])
    hdr["id"] = compute_id(hdr, parts)
    out = bytearray(struct.pack(HDR_FMT, *(hdr[f] for f in FIELDS)))
    out += b"\0" * (page - len(out))
    for key in ("kernel", "ramdisk", "second", "dt"):
        blob = parts[key]
        out += blob + b"\0" * (pages(len(blob), page) * page - len(blob))
    # The reference image has no trailing data beyond the page-aligned payload; keep it that way.
    image = prefix + bytes(out)
    if len(image) > PARTITION_LIMIT:
        raise SystemExit(f"image is {len(image)} bytes, larger than the 16 MiB KERNEL partition")
    Path(out_path).write_bytes(image)
    return summary(out_path)


def main(argv):
    if len(argv) >= 2 and argv[0] == "info":
        print(json.dumps([summary(p) for p in argv[1:]], indent=2))
    elif len(argv) == 3 and argv[0] == "unpack":
        prefix, hdr, parts, end, body = parse(Path(argv[1]).read_bytes())
        outdir = Path(argv[2])
        outdir.mkdir(parents=True, exist_ok=True)
        (outdir / "dhtb.bin").write_bytes(prefix)
        for key, blob in parts.items():
            (outdir / key).write_bytes(blob)
    elif len(argv) == 5 and argv[0] == "repack":
        print(json.dumps(repack(*argv[1:]), indent=2))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
