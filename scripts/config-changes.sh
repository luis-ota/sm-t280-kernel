#!/bin/sh
# Config deltas applied on top of kernel-running.config (/proc/config.gz of the running kernel).
# Usage: config-changes.sh <variant> <path/to/.config>   (run from the kernel source tree)
set -eu
variant=$1
cfg=$2
c() { scripts/config --file "$cfg" "$@"; }

# Both variants: keep "3.10.108" as the exact release string (no "+"/git suffix).
c --disable LOCALVERSION_AUTO --set-str LOCALVERSION ""

# Both variants: modules that are currently out-of-tree, built in-tree now.
c --module SC2331 --enable SC2331_MEM_ALLOC
c --module ZRAM
c --module BT_HCIUART --enable BT_HCIUART_H4

[ "$variant" = baseline ] && exit 0

# --- Docker: namespaces (USER_NS intentionally left off: optional, and 3.10 userns is a
#     well-known privilege-escalation surface; dockerd does not need it without userns-remap).
c --enable NAMESPACES --enable UTS_NS --enable IPC_NS --enable PID_NS --enable NET_NS \
  --disable USER_NS

# --- Docker: cgroup v1 controllers
c --enable CGROUP_DEVICE \
  --enable CPUSETS --enable PROC_PID_CPUSET \
  --enable MEMCG --enable MEMCG_SWAP --disable MEMCG_KMEM \
  --enable CFS_BANDWIDTH \
  --enable CGROUP_PERF

# --- Docker: IPC
c --enable POSIX_MQUEUE

# --- Docker: networking (bridge + veth + NAT, iptables legacy backend; 3.10 has no nf_tables)
c --enable VETH \
  --enable BRIDGE --enable BRIDGE_NETFILTER --enable BRIDGE_IGMP_SNOOPING \
  --enable NETFILTER_ADVANCED \
  --enable NETFILTER_XT_MATCH_ADDRTYPE --enable NETFILTER_XT_MATCH_CONNTRACK \
  --enable NETFILTER_XT_MARK --enable NETFILTER_XT_MATCH_MARK \
  --enable NF_CONNTRACK_IPV4 --enable NF_NAT_IPV4 \
  --enable IP_NF_FILTER --enable IP_NF_TARGET_MASQUERADE --enable IP_NF_TARGET_REDIRECT \
  --enable NF_CONNTRACK_IPV6 --enable IP6_NF_IPTABLES --enable IP6_NF_FILTER \
  --enable NF_NAT_IPV6 --enable IP6_NF_TARGET_MASQUERADE \
  --enable DUMMY

# --- Keys (already =y; asserted)
c --enable KEYS
