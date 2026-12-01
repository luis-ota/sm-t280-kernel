#!/bin/bash
# Runs INSIDE tablet-kernel-alpine:3.21.
#   /scripts  (ro)  this scripts/ directory
#   /ref      (ro)  parent recovery workspace
#   /dl       (ro)  kernel-docker/downloads (verified tarballs)
#   /b        (rw)  kernel-docker/build/<variant>
# Usage: inner-build.sh <baseline|docker>
set -euo pipefail
variant=$1
JOBS=${JOBS:-8}
PM=/ref/pmaports/device/testing/linux-samsung-gtexswifi
SRC=/b/linux
O=/b/out
STAGE=/b/stage
CROSS=armv7-alpine-linux-musleabihf-
MK=(make -C "$SRC" O="$O" ARCH=arm CROSS_COMPILE="$CROSS" HOSTCFLAGS=-fcommon
    KBUILD_BUILD_USER=pmos KBUILD_BUILD_HOST=build KBUILD_BUILD_VERSION=3-postmarketOS)

echo "== [1] fresh source tree from kernel-reference commit d2e4ebf8"
rm -rf "$SRC" "$O" "$STAGE"
mkdir -p "$SRC" "$O" "$STAGE"
tar -xf /b/src.tar -C "$SRC"
cd "$SRC"

echo "== [2] pmaports v24.12 patches (APKBUILD source order) + downstreamkernel_prepare"
for p in gcc8-fix-put-user.patch replace-solaris-style-directive.patch printk-fix.patch \
         x11-fix.patch fix-check-lxdialog-makefile.patch fix-check-lxdialog.patch; do
    echo "   patch $p"
    patch -p1 --no-backup-if-mismatch < "$PM/$p" > /dev/null
done
cp /ref/pmaports/main/devicepkg-dev/compiler-gcc.h include/linux/compiler-gcc.h
find . -type f \( -name Makefile -o -name Makefile.common -o -name Kbuild \) -print0 |
    xargs -0 sed -i -e 's/-Werror-/-W/g' -e 's/-Werror=/-W/g' -e 's/-Werror//g'
touch .scmversion

echo "== [3] config: kernel-running.config + $variant deltas"
cp /ref/kernel-running.config "$O/.config"
sh /scripts/config-changes.sh "$variant" "$O/.config"
"${MK[@]}" olddefconfig > /b/olddefconfig.log 2>&1
cp "$O/.config" /b/config
"${MK[@]}" -s kernelrelease | tail -1 | tee /b/kernelrelease
[ "$(cat /b/kernelrelease)" = 3.10.108 ] || { echo "unexpected kernelrelease"; exit 1; }

echo "== [4] zImage + dtbs + in-tree modules (same flags as the proven pmOS build)"
"${MK[@]}" -j"$JOBS" > /b/build.log 2>&1 || { tail -60 /b/build.log; exit 1; }
"${MK[@]}" -j"$JOBS" dtbs >> /b/build.log 2>&1 || { tail -60 /b/build.log; exit 1; }
ls -la "$O/arch/arm/boot/zImage"
cp "$O/arch/arm/boot/zImage" /b/zImage
cp "$O/Module.symvers" /b/Module.symvers
cp "$O/System.map" /b/System.map

echo "== [5] rebuild, stage and verify matching modules"
# Enforce architecture and stack-protector flags explicitly: old cc-option probes
# may fail during M= builds with a modern default-PIE/default-SSP cross compiler.
bash /scripts/rebuild-modules.sh

echo "== [6] dt.img via dtbTool-sprd v1.1.2 (same as pmaports)"
rm -rf /b/dtbtool && mkdir -p /b/dtbtool
tar -xzf /dl/dtbtool/dtbtool-sprd-v1.1.2.tar.gz -C /b/dtbtool --strip-components=1
gcc -o /b/dtbtool/dtbTool-sprd /b/dtbtool/dtbtool.c
/b/dtbtool/dtbTool-sprd -p "$O/scripts/dtc/" -o /b/dt.img "$O/arch/arm/boot/dts/" > /b/dtbtool.log 2>&1
sha256sum /b/zImage /b/dt.img /b/modules-3.10.108.tar.gz
echo "== done ($variant)"
