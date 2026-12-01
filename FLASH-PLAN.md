# SM-T280 experimental kernel: flashing and rollback plan

**Do not execute until build verification is complete and the owner authorizes flashing.**
No flash, reboot, package installation, or device modification was performed during the build.

## Preconditions

1. Verify all checksums in `out/SHA256SUMS` and review `out/verification.json` and the report.
2. Keep the original working boot image on the host:
   `../work-legacy/chroot_rootfs_samsung-gtexswifi/boot/boot.img`.
   Its required SHA-256 is
   `4c3fee1ccade6afd346dbd91692dcaf8bccea249be0415ac469cdb84ff45b4f3`.
3. Ensure a charged battery, reliable USB cable, Heimdall, and physical access to Download Mode.
4. Treat the existing Wi-Fi and Bluetooth modules as ABI-incompatible until the CRC analysis says otherwise.
   **The release string being unchanged does not establish compatibility.** Before deployment, back up
   existing modules and the WCN loader, stage the matching rebuilt modules (no force-loading), and
   update the WCN loader's `MODULE_SHA256` if replacing `compiledsprdwl.ko`.
   For this delivered candidate, its required new value is
   `727e135c89b823459a35f9b9c1e92cebfb3951242cef38a749fb4e9700d2f9ca`.
   CRC analysis confirms the existing Wi-Fi, zram and hci_uart files are incompatible;
   replacing all three is mandatory despite unchanged release/vermagic.
   Old zram and hci_uart modules also need replacement. Do not overwrite the rollback copies.
   Read-only inspection found that `/etc/init.d/tablet-zram` directly loads
   `/lib/modules/3.10.108/extra/zram.ko`; extracting the new tarball to its standard `kernel/`
   path alone does not replace that hard-coded file. Either stage the matching rebuilt zram
   at `extra/zram.ko` with an external backup, or deliberately update that service path.
   The WCN loader directly loads `/usr/local/lib/sm-t280-wcn/compiledsprdwl.ko`, not the
   tarball's standard `kernel/drivers/net/wireless/sc2331/sprdwl.ko`. Stage the rebuilt Wi-Fi
   module at that explicit loader path and update its hash, or deliberately change both paths.
   No automatic hci_uart startup reference was found in the inspected init/conf files;
   boot-time Bluetooth setup is not established by the fact it is loaded right now.
5. Inspect the reused initramfs for embedded modules; if it contains modules whose imported CRCs
   differ, stop: exact reuse of that initramfs is incompatible with this kernel.

## Flash (owner/main-agent action only)

Enter Download Mode physically: Power + Home + Volume Down; confirm the warning as prompted.
Only flash the `KERNEL` partition. Do not upload a PIT or repartition. Do not flash recovery,
bootloader, EFS, prodnv, SYSTEM, or any other partition.

```sh
heimdall detect
heimdall flash --KERNEL ./out/boot.img
```

This command normally reboots the tablet. This document is not authorization to execute it.
After boot, restore the host USB address `172.16.42.2/24` if needed and verify SSH at `172.16.42.1`.
Read `uname -a`, `/proc/config.gz`, `dmesg`, `/proc/cgroups`, `/proc/filesystems`, and module logs.
Check USB RNDIS first, then root filesystem, matching modules, WCN initialization, Bluetooth, and zram.
Only after those checks should separately authorized userspace Docker installation be attempted.

## Rollback

If SSH does not return or the kernel loops, use physical Download Mode (not SSH). The existing
recovery partition is preserved. Flash only the original working boot image:

```sh
sha256sum ../work-legacy/chroot_rootfs_samsung-gtexswifi/boot/boot.img
heimdall detect
heimdall flash --KERNEL ../work-legacy/chroot_rootfs_samsung-gtexswifi/boot/boot.img
```

Verify the hash above **before** flashing. Restore the old module files and original WCN loader
from backups if they were changed during deployment. A boot-image rollback alone does not undo
userspace/module-file changes. Never force-load new modules into the rolled-back kernel.
