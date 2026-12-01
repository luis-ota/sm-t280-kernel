# Experimental Docker-capable kernel for the Samsung SM-T280

An experimental downstream Linux 3.10.108 kernel for the Galaxy Tab A 7.0 SM-T280 running postmarketOS v24.12. This repository contains build and verification scripts, not a ready-to-flash image or a complete standalone kernel source tree.

## Tested on one device

- The experimental kernel booted; SSH over USB and Wi-Fi worked.
- Rebuilt SC2331 Wi-Fi and zram modules loaded; compressed swap worked.
- Docker 27.3.1 started with cgroup v1 and the `vfs` storage driver. An ARMv7 Alpine 3.21 container ran with `--network none` and exited successfully.
- Container networking, automatic startup, sustained reliability, and Coolify were **not** validated. Official Coolify helper images inspected did not offer ARMv7.

This old kernel and end-of-life OS are **not suitable for untrusted workloads or public exposure**. OverlayFS is absent; `vfs` uses substantial disk space. See [USERSPACE.md](USERSPACE.md) for limitations and sources.

## Building and recovery

The scripts are extracted from a device-specific recovery workspace. They expect the original running configuration, exact source commit, pmaports inputs, and a working device boot image in specific sibling paths; these inputs are **not included**. Inspect `scripts/build-all.sh` and its dependencies before use. The cleaned end-to-end wrapper has not been rerun from scratch.

**Do not flash another device using this project's device-specific boot image or hashes.** Before any flash, back up and verify your own working boot image and module files, confirm physical Download Mode and recovery access, and review [FLASH-PLAN.md](FLASH-PLAN.md). Module ABI changes mean the old Wi-Fi and zram modules cannot simply be reused; rollback also requires restoring the old modules and loader. Never force-load mismatched modules.

[REPORT.md](REPORT.md) records pre-flash build verification, not the later live test. The full device restoration story is in [sm-t280-headless](https://github.com/luis-ota/sm-t280-headless).
