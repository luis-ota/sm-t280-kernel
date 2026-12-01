#!/bin/bash
# Run inside the tool image, with the completed build mounted at /b.
set -euo pipefail
SRC=/b/linux
O=/b/out
STAGE=/b/stage
CROSS=armv7-alpine-linux-musleabihf-
MK=(make -C "$SRC" O="$O" ARCH=arm CROSS_COMPILE="$CROSS" HOSTCFLAGS=-fcommon)
FLAGS='-fno-pie -fno-pic -marm -march=armv7-a -fno-stack-protector'
for d in drivers/net/wireless/sc2331 drivers/staging/zram drivers/bluetooth; do
    "${MK[@]}" -j"${JOBS:-4}" KCFLAGS="$FLAGS" M="$d" modules >> /b/modules-fixed.log 2>&1 \
        || { tail -60 /b/modules-fixed.log; exit 1; }
done
MODDIR="$STAGE/lib/modules/3.10.108/kernel"
install -Dm644 "$O/drivers/net/wireless/sc2331/sprdwl.ko" "$MODDIR/drivers/net/wireless/sc2331/sprdwl.ko"
install -Dm644 "$O/drivers/staging/zram/zram.ko" "$MODDIR/drivers/staging/zram/zram.ko"
install -Dm644 "$O/drivers/bluetooth/hci_uart.ko" "$MODDIR/drivers/bluetooth/hci_uart.ko"
mkdir -p /b/modules-unstripped
for k in $(find "$MODDIR" -name '*.ko'); do
    cp "$k" /b/modules-unstripped/
    ${CROSS}strip --strip-debug "$k"
    if ${CROSS}readelf -r "$k" | grep -Eq 'R_ARM_(GOT|THM_CALL|THM_JUMP24|BASE_PREL|GOTOFF)'; then
        echo "Unsupported module relocation in $k" >&2; exit 1
    fi
    if ${CROSS}nm -u "$k" | grep -q '__stack_chk'; then
        echo "Unexpected stack-protector dependency in $k" >&2; exit 1
    fi
    modinfo "$k" | grep -E '^(vermagic|srcversion|depends)'
done
cp "$O/modules.order" "$O/modules.builtin" "$STAGE/lib/modules/3.10.108/"
depmod -b "$STAGE" -F /b/System.map -e 3.10.108 2> /b/depmod-fixed.log
if grep -q 'unknown symbol' /b/depmod-fixed.log; then
    cat /b/depmod-fixed.log >&2; exit 1
fi
tar -C "$STAGE" --owner=0 --group=0 --numeric-owner -czf /b/modules-3.10.108.tar.gz lib
