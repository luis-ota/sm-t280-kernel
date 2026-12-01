# Userspace feasibility and remaining blockers

## Package availability (Alpine v3.21 armv7 APKINDEX, inspected read-only)

| Package | Version observed |
|---|---|
| docker / docker-engine | 27.3.1-r5 |
| docker-cli | 27.3.1-r5 |
| containerd | 2.0.0-r5 |
| runc | 1.2.2-r5 |
| fuse-overlayfs | 1.14-r0 |
| iptables | 1.8.11-r1 |

These are availability observations, not a recommendation to deploy old unpatched packages.
No packages were installed on the tablet.
An isolated, disposable x86_64 Alpine container also ran an ARMv7 `apk add --simulate`
dependency resolution against signature-verified Alpine indexes, with an empty target
database and trusted public keys copied from local pmbootstrap. It resolved Docker,
docker-openrc and iptables successfully: 28 packages / 207 MiB projected installed size.
The output in `out/alpine-armv7-docker-resolution.txt` says "Installing", but that is apk's
simulation wording: it is **not** a target installation or a runtime test.

## Linux 3.10 limitations

Use rootful Docker, cgroup v1 with the cgroupfs driver, legacy iptables (not nftables), and
the classic image store with the `vfs` storage driver. Kernel configuration alone does not
mount cgroup controllers or enable forwarding. All require post-boot verification.
Read-only inspection of the current tablet showed no mounted cgroup hierarchy in
`/proc/mounts`; having the filesystem listed in `/proc/filesystems` is not enough.
The future OpenRC setup must mount the required cgroup-v1 controllers before starting Docker.
Verify `iptables --version` reports the legacy backend; an nft backend cannot work without
nf_tables in this kernel. The PID controller is absent from upstream 3.10, so per-container
PID limits are unavailable; do not claim `--pids-limit` enforcement.

The upstream runc v1.2.2 source has an explicit fallback from memfd (3.17+) to O_TMPFILE
(3.11+) to a classic unlinked temporary file in `libcontainer/dmz/cloned_binary_linux.go`.
It does not unconditionally require memfd. Seccomp loading with flags=0 uses
`PR_SET_SECCOMP`, not the newer seccomp syscall (`libcontainer/seccomp/patchbpf/enosys_linux.go`).
The default rootful flow does not inherently require pidfd or a cgroup namespace; optional
pidfd-socket, seccomp-notify, rootless, cgroup-v2, and explicit cgroup namespace requests must
not be assumed to work. The cgroup file helper includes an openat2 fallback to securejoin.
**This is source-level feasibility evidence, not proof of successful container execution.**
No newest-compatible runtime version can be claimed without running it on the target kernel.
Do not downgrade to insecure historical runc releases merely to mask an unsupported syscall.

Sources:
- https://raw.githubusercontent.com/opencontainers/runc/v1.2.2/libcontainer/SPEC.md
  (3.10 recommended; 2.6.2x only with backports; mounted cgroups required)
- https://github.com/opencontainers/runc/tree/v1.2.2/libcontainer
- https://github.com/opencontainers/runc/issues/5113 (no single explicit kernel floor; enterprise
  3.10 kernels contain backports and are not equivalent to this downstream kernel)
- https://containerd.io/docs/2.3/ (4.x is the general recommended baseline; snapshotters differ)
- https://dl-cdn.alpinelinux.org/alpine/v3.21/community/armv7/APKINDEX.tar.gz

## Storage

OverlayFS does not exist in this 3.10 source tree. An old v18 patch targeting 3.10-rc7 exists
at https://github.com/adilinden-oss/overlayfs-patches, but it is not evidence of compatibility
with modern overlay2 (multiple lowerdirs, modern semantics and security fixes). It is deliberately
not applied blindly. Docker documents overlay2 prerequisites as Linux 4.0+, or the heavily
backported RHEL/CentOS 3.10.0-514+. The version number 3.10.108 alone does not qualify.

Use `vfs` as the experimental fallback; it deep-copies layers and consumes substantial space.
Do not assume the available fuse-overlayfs package works with this old FUSE implementation.
Do not add or format Btrfs merely as a workaround without explicit storage authorization.

The tablet root filesystem had ~945 MiB free. This is not adequate for general builds/images.
The microSD is reported to be a counterfeit ~4 GB card under test: it is not reliable persistent
storage and should not host Docker data until capacity/integrity tests and owner approval.

Sources:
- https://docs.docker.com/engine/storage/drivers/overlayfs-driver/
- https://docs.docker.com/engine/storage/drivers/vfs-driver/

## Coolify is a separate blocker

Read-only registry manifest inspection of `ghcr.io/coollabsio/coolify-helper:latest` and
`ghcr.io/coollabsio/sentinel:latest` found only linux/amd64 and linux/arm64, not ARMv7.
The main Coolify image likewise did not advertise ARMv7. This was registry inspection only;
no Coolify installation or server was contacted or changed. Successful Docker support would
not establish compatibility with Coolify-managed deployment tooling. Rebuilding helpers and
all workloads for ARMv7 is separate, unapproved work. No x86/ARM64 emulation is proposed.

The 3.10 kernel and archived postmarketOS release must not be treated as a secure production
container host, and should not be exposed to untrusted workloads or the public Internet.
