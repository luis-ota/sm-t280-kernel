# SM-T280 experimental Docker kernel verification report

## Safety and scope

No flashing, rebooting, package installation, filesystem modification, or block-device writes
were performed on the tablet. Tablet commands were limited to SSH reads. No Coolify deployment,
core/sides server, Prometheus, or Grafana service was touched. Registry manifest queries are
read-only. All build files are confined to `kernel-docker/`; parent recovery files remain unchanged.

## Baseline reproduction

- Exact source commit: `d2e4ebf84f685a87acd90650f998facdefe06c51`.
- Running config SHA-256: `cb3c7bc652f121083607fd9de758e56cda81593cb46c855c71062358d678e878`.
  A fresh read of `/proc/config.gz` matched the saved file.
- Compiler: pmOS v24.12 `gcc-armv7` 14.2.0-r4, reporting Alpine GCC 14.2.0, matching `/proc/version`.
- All six APKBUILD patches and the original devicepkg compiler header were applied to a clean
  `git archive` copy; the reference working tree was not modified.
- Baseline kernel completed successfully. **All 6,617 existing exported-symbol CRCs matched
  the running kernel**; two additional exports appeared from enabling the matching module set.
- Prebuilt Wi-Fi: **145/145 imported-symbol CRCs matched** the baseline kernel. The rebuilt
  driver's `srcversion` also matched: `77619329E87BD9F6BC9B340`.
- Baseline `dtbTool-sprd` output matched the original `dt.img` exactly:
  `cd9e9b8970603606f1f9004cb4e1bad6a9f5712a3bfcdb43c2a8b42cf0f2b0c1`.
- Repacking the original zImage and DT payload reproduced the entire working boot image
  exactly: `4c3fee1ccade6afd346dbd91692dcaf8bccea249be0415ac469cdb84ff45b4f3`.

## Module compiler correction

The first Alpine module-only rebuild exposed GCC default stack-protector references in zram
(`__stack_chk_guard`, `__stack_chk_fail`) that the kernel does not export. The corrected module
build explicitly uses `-fno-pie -fno-pic -marm -march=armv7-a -fno-stack-protector`.
After correction, baseline module imported CRC checks passed: hci_uart 37/37, sprdwl 145/145,
zram 63/63. Unsupported ARM GOT/Thumb relocations and stack-check imports are rejected by
the build script. Depmod reports no unknown symbols; its only remaining old-kernel metadata
warning is the absent `modules.builtin.modinfo` (a file Linux 3.10 does not generate).

## Boot layout invariants

| Field | Working image / required candidate value |
|---|---|
| DHTB prefix | 512 bytes, exact original bytes |
| Android magic | `ANDROID!` |
| Page size | 2048 |
| Kernel address | `0x00008000` |
| Ramdisk address | `0x01000000` |
| Second address | `0x00f00000` |
| Tags address | `0x00000100` |
| Ramdisk size | 7,222,191 bytes, exact payload reused |
| Second size | 0 |
| DT size | 380,928 bytes, exact payload reused |
| Original kernel size | 5,268,816 bytes |
| Original total image | 12,876,288 bytes |
| KERNEL partition capacity | 16,777,216 bytes |

The original cmdline includes the deviceinfo arguments **plus** pmOS boot/root UUIDs and
rootfs options. It is copied from the boot image, not reconstructed from deviceinfo alone.
Only the kernel payload, header kernel-size word, and recomputed Android SHA-1 ID may differ.
`out/verification.json` is the machine-readable final comparison when finalization succeeds.
No module payloads were found in the reused initramfs. USB kernel configuration comparisons
are preserved as `out/usb-config.diff`; no USB changes were found.

## Final candidate artifacts

Finalization completed successfully, including imported-symbol CRC assertions for all new
modules, boot-layout assertions, image ID recomputation and the 16 MiB size guard.

| Artifact | Size / SHA-256 |
|---|---|
| `out/boot.img` | 12,962,304 bytes; `4df5c40247744a8feecc616fa8b9a954b9de29b799df355a366b3b833c421787` |
| `out/zImage` | 5,354,832 bytes; `58189b5578889c64f10f5057f06be36007d6256f28ac5d2d3c2aa33da0a28944` |
| `out/modules-3.10.108.tar.gz` | `3cce18758a09ec001957a8f914a0850339e6dd6c9fe759336e47b31041322af8` |
| `out/.config` | `6ee4d98c42d45b197300b8db6f5eef603a07af87a745d2d66af86b59c8a68539` |

The candidate leaves **3,814,912 bytes** of headroom in the KERNEL partition. Both the reused
and independently rebuilt `dt.img` match the original. The only changed Android header fields
are `kernel_size` and `id`. The ramdisk, second payload, DT payload, DHTB prefix, page size,
all load addresses and the entire cmdline are identical. `sha256sum -c SHA256SUMS` passed
for all seven listed artifacts.
The final tarball was independently extracted in a disposable container: all three vermagics
matched, no forbidden GOT/Thumb relocations or stack-protector imports were found, and the
rebuilt DT image matched the reused DT image. `out/final-checks.txt` records these passing
checks plus final script syntax checks. `out/config-verification.json` records assertions
for the requested enabled options, module selections/H4 and unchanged USB/Android settings.

### Final module ABI analysis — replacement is mandatory

| Module | Imports | Matching against new kernel | Result |
|---|---:|---:|---|
| Old prebuilt sprdwl | 145 | 76 | **69 mismatches; cannot be reused** |
| Old zram | 63 | 43 | **20 mismatches; cannot be reused** |
| Old hci_uart | 37 | 16 | **21 mismatches; cannot be reused** |
| New sprdwl | 144 | 144 | All imported symbols match |
| New zram | 63 | 63 | All imported symbols match |
| New hci_uart | 37 | 37 | All imported symbols match |

All old Wi-Fi imports still exist, but many CRCs changed due to config-dependent types.
In particular, `module_layout` changed from `0xb71617af` to `0x2cc3274b`. Keeping the release
and vermagic identical does **not** make any of these old modules loadable. Never force-load
them. Detailed per-symbol evidence is in `out/*-crcs.json` and `out/*-imports.tsv`.

The rebuilt modules retain `3.10.108 SMP preempt mod_unload modversions ARMv7` vermagic.
SC2331 source version remains `77619329E87BD9F6BC9B340`; the new module has 144 imports
because config/compile-time selections changed. Its byte hash, not the source version or
vermagic, must be supplied to the WCN loader:

```text
MODULE_SHA256 = '727e135c89b823459a35f9b9c1e92cebfb3951242cef38a749fb4e9700d2f9ca'
```

This is the stripped `sprdwl.ko` included in the final tarball, replacing the loader's old
hash `ebdea78fe683831b4e27c6f5c9a768295bf678ead428de1ea9f65a2fdb20f553`.
No loader or module file was changed on the tablet.

### Moby check-config result

The pinned upstream checker ran against the final `.config` and returned **exit 1**; it is
not an all-green result. Required namespaces, cgroup device/cpuset/memory, veth, bridge,
bridge netfilter, addrtype/conntrack, IPv4/IPv6 NAT, POSIX message queues, keys, seccomp,
DEVPTS multiple instances and swap accounting are enabled. Important remaining findings:

- `IP_NF_NAT` and `IP6_NF_NAT`: absent under those symbol names in this vendor tree. The
  actual NAT tables are built under `NF_NAT_IPV4=y` and `NF_NAT_IPV6=y` (confirmed in the
  netfilter Makefiles; IPv4 `iptable_nat.c` registers the `nat` table per network namespace).
- `NETFILTER_XT_MATCH_IPVS` / IPVS: not enabled. No Swarm/IPVS support is claimed.
- OverlayFS, Btrfs and ZFS: absent; the checker does not model `vfs`, so its storage check
  fails. `vfs` is the intended experimental Docker fallback, not overlay2.
- PID cgroup: absent from upstream 3.10. USER_NS is intentionally off; rootless/remap is not
  supported by this candidate. Optional kmem/perf/blkio/hugetlb, nftables and other checks
  remain missing. MEMCG_SWAP and MEMCG_SWAP_ENABLED are enabled.

Only the checker's `uname -r` query was overridden to the target version for conditional
CONFIG checks; its runtime cgroup/sysctl/device/limit sections still describe the build
host, not the tablet. In particular, its printed cgroupv2 hierarchy is **not target support**.
The tablet remains a cgroup-v1-only kernel and had no mounted hierarchy during read-only
inspection. A target runtime check and a real container test are still required after an
owner-authorized boot and userspace setup.

### Build-script verification caveat

The full compiler invocation, DT generation, corrected module rebuild and finalization all
completed successfully. Two orchestration issues were corrected: a zsh-reserved `status`
variable in an ad-hoc wait command, and an in-flight wrapper edit that caused a trailing
shell parse error after the container had already completed its build. Final scripts pass
shell syntax checks. The cleaned end-to-end wrapper was not subsequently rerun from a
fresh source tree; the final artifacts come from the completed build stages and successful
finalization described above.

## Interpretation and deployment limitations

This is a cross-compiled candidate, **not a boot-tested kernel or proof of running Docker**.
Preserving USB configuration and the exact initramfs is necessary but cannot guarantee SSH
will return after boot. Recovery is physical Download Mode and the original boot image.
See `FLASH-PLAN.md` before staging modules or flashing; the existing Wi-Fi loader and zram
service use hard-coded module paths that tarball extraction alone does not update.

`USERSPACE.md` documents ARMv7 package availability, source-level runc compatibility,
cgroup-v1/legacy-iptables requirements, missing OverlayFS and `vfs` fallback, inadequate storage,
and the separate absence of ARMv7 images for official Coolify helpers. There is no production
readiness or Coolify compatibility claim.
