"""Assert the candidate's requested config and unchanged USB/Android gadget settings."""
import json
import sys
from pathlib import Path

def read(path):
    return dict(line.split("=", 1) for line in Path(path).read_text().splitlines() if line.startswith("CONFIG_") and "=" in line)

old, new = map(read, sys.argv[1:3])
required = "NAMESPACES NET_NS PID_NS IPC_NS UTS_NS CGROUPS CGROUP_DEVICE CPUSETS MEMCG MEMCG_SWAP MEMCG_SWAP_ENABLED VETH BRIDGE BRIDGE_NETFILTER NETFILTER_XT_MATCH_ADDRTYPE NETFILTER_XT_MATCH_CONNTRACK NF_NAT NF_NAT_IPV4 IP_NF_FILTER NF_NAT_IPV6 POSIX_MQUEUE KEYS SECCOMP SECCOMP_FILTER DEVPTS_MULTIPLE_INSTANCES".split()
assert all(new.get("CONFIG_" + key) == "y" for key in required)
assert all(new.get("CONFIG_" + key) == "m" for key in ("SC2331", "ZRAM", "BT_HCIUART"))
assert new.get("CONFIG_BT_HCIUART_H4") == "y"
keys = {key for key in old.keys() | new.keys() if key.startswith(("CONFIG_USB", "CONFIG_ANDROID"))}
assert all(old.get(key) == new.get(key) for key in keys)
result = {"required_enabled": required, "modules": ["SC2331", "ZRAM", "BT_HCIUART"], "h4": True, "usb_android_enabled_settings_unchanged": True}
Path(sys.argv[3]).write_text(json.dumps(result, indent=2) + "\n")
print("Required configuration and unchanged USB/Android gadget settings: PASS")
