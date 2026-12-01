"""Verify the old and new boot headers and all preserved payloads."""
import json
import sys
from pathlib import Path
from bootimg import parse, summary

old, new, output = map(Path, sys.argv[1:])
op, oh, ob, _, _ = parse(old.read_bytes())
np, nh, nb, _, _ = parse(new.read_bytes())
changed = [k for k in oh if oh[k] != nh[k]]
assert set(changed) <= {"kernel_size", "id"}, changed
assert op == np and ob["ramdisk"] == nb["ramdisk"] and ob["dt"] == nb["dt"]
assert ob["second"] == nb["second"]
result = {"old": summary(old), "new": summary(new), "changed_header_fields": changed,
          "dhtb_ramdisk_second_dt_identical": True}
assert result["new"]["fits_16MiB_KERNEL"]
assert result["new"]["id"] == result["new"]["id_recomputed"]
output.write_text(json.dumps(result, indent=2) + "\n")
print(json.dumps(result, indent=2))
