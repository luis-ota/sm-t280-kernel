"""Compare modprobe --dump-modversions output with the freshly built Module.symvers."""
import json
import sys
from pathlib import Path

imports, exports, output = map(Path, sys.argv[1:])
expected = {p[1]: int(p[0], 16) for line in exports.read_text().splitlines() if len(p := line.split()) >= 2}
rows = []
for line in imports.read_text().splitlines():
    crc, name = line.split()[:2]
    actual = expected.get(name)
    rows.append({"symbol": name, "module_crc": crc, "kernel_crc": None if actual is None else f"0x{actual:08x}", "matches": actual == int(crc, 16)})
result = {"imports": len(rows), "matching": sum(r["matches"] for r in rows), "mismatches": [r for r in rows if not r["matches"]], "symbols": rows}
output.write_text(json.dumps(result, indent=2) + "\n")
print(json.dumps({k: v for k, v in result.items() if k != "symbols"}, indent=2))
