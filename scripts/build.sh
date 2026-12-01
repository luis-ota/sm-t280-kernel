#!/bin/sh
# Host wrapper. Usage: scripts/build.sh <baseline|docker>
#   baseline = running config + in-tree sprdwl/zram/hci_uart (used to prove the build reproduces
#              the running kernel's exported-symbol CRCs and the prebuilt sprdwl srcversion)
#   docker   = baseline + Docker kernel options
# Nothing here touches the tablet. Requires: docker, git (read-only use of kernel-reference).
set -eu
variant=${1:?usage: build.sh baseline|docker}
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
kd=$(dirname "$here")
ref=$(dirname "$kd")
b="$kd/build/$variant"
mkdir -p "$b"

printf '%s  %s\n' \
  4c3fee1ccade6afd346dbd91692dcaf8bccea249be0415ac469cdb84ff45b4f3 \
  "$ref/work-legacy/chroot_rootfs_samsung-gtexswifi/boot/boot.img" | sha256sum -c -
printf '%s  %s\n' \
  3fe3398bf89a12f47b2dc409912dfac88413467e09af66244dcf359a30a220f5c44413458566f7d762bc4cfcbf1d3404dd74160617df8ef020fa383e53017c82 \
  "$kd/downloads/dtbtool/dtbtool-sprd-v1.1.2.tar.gz" | sha512sum -c -

docker build -q -t tablet-kernel-alpine:3.21 -f "$here/Dockerfile" "$here" >/dev/null

# Pristine sources of the exact commit that the running kernel was built from (read-only on the repo;
# the working tree of kernel-reference has local patch edits, so it is NOT copied as-is).
git -C "$ref/kernel-reference" archive --format=tar d2e4ebf84f685a87acd90650f998facdefe06c51 > "$b/src.tar"
sha256sum "$b/src.tar" "$ref/kernel-running.config" \
    "$ref/pmaports/main/devicepkg-dev/compiler-gcc.h" > "$b/input-sha256sums"

docker run --rm \
    -u "$(id -u):$(id -g)" \
    -e JOBS="${JOBS:-8}" \
    -v "$here:/scripts:ro" \
    -v "$ref:/ref:ro" \
    -v "$kd/downloads:/dl:ro" \
    -v "$b:/b" \
    tablet-kernel-alpine:3.21 bash /scripts/inner-build.sh "$variant"
