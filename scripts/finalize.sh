#!/bin/sh
# Runs inside the Alpine build image with /ref read-only and /kd writable.
set -eu
b=/kd/build/docker
out=/kd/out
old=/ref/work-legacy/chroot_rootfs_samsung-gtexswifi/boot
test -s "$b/zImage"
test -s "$b/modules-3.10.108.tar.gz"
cp "$b/config" "$out/.config"
uv run --no-project /kd/scripts/verify-config.py /ref/kernel-running.config "$out/.config" "$out/config-verification.json"
cp "$b/zImage" "$out/zImage"
cp "$b/modules-3.10.108.tar.gz" "$out/"
cp "$b/Module.symvers" "$out/Module.symvers"
cp "$b/dt.img" "$out/dt-rebuilt.img"
# The verified, known-working DT payload is reused intentionally. A newly generated
# dt.img is retained for comparison; this task changes no hardware bindings.
cp "$old/dt.img" "$out/dt.img"
uv run --no-project /kd/scripts/bootimg.py repack "$old/boot.img" "$b/zImage" "$old/dt.img" "$out/boot.img" > "$out/new-boot.json"
uv run --no-project /kd/scripts/verify-boot.py "$old/boot.img" "$out/boot.img" "$out/verification.json"
gzip -c "$out/.config" > "$out/config.gz"
# The checker uses uname -r for version-conditional CONFIG checks. Override only
# that query to inspect the target kernel rather than the x86 Docker host.
# Its cgroup mounts/sysctls/devices/limits still refer to the BUILD HOST and must
# not be represented as runtime verification of the tablet.
mkdir -p /tmp/target-uname
printf '%s\n' '#!/bin/sh' 'if [ "$1" = -r ]; then echo 3.10.108; else /bin/uname "$@"; fi' > /tmp/target-uname/uname
chmod +x /tmp/target-uname/uname
set +e
PATH="/tmp/target-uname:$PATH" NO_COLOR=1 sh /kd/downloads/moby/check-config.sh "$out/config.gz" > "$out/check-config.txt" 2>&1
rc=$?
set -e
printf '%s\n' "$rc" > "$out/check-config.exit-code"
modprobe --dump-modversions /ref/wifi-stage/compiledsprdwl.ko > "$out/prebuilt-sprdwl-imports.tsv"
if [ -s /kd/build/baseline/Module.symvers ]; then
    uv run --no-project /kd/scripts/compare-modversions.py /ref/kernel-symbol-versions.tsv \
        /kd/build/baseline/Module.symvers "$out/baseline-running-export-crcs.json"
    uv run --no-project /kd/scripts/compare-modversions.py "$out/prebuilt-sprdwl-imports.tsv" \
        /kd/build/baseline/Module.symvers "$out/baseline-prebuilt-sprdwl-crcs.json"
fi
uv run --no-project /kd/scripts/compare-modversions.py "$out/prebuilt-sprdwl-imports.tsv" "$b/Module.symvers" "$out/prebuilt-sprdwl-crcs.json"
for pair in zram:/ref/bluetooth-build/drivers/staging/zram/zram.ko hci_uart:/ref/bluetooth-build/drivers/bluetooth/hci_uart.ko; do
    name=${pair%%:*}
    path=${pair#*:}
    modprobe --dump-modversions "$path" > "$out/old-$name-imports.tsv"
    uv run --no-project /kd/scripts/compare-modversions.py "$out/old-$name-imports.tsv" "$b/Module.symvers" "$out/old-$name-crcs.json"
done
: > "$out/module-sha256sums"
for k in "$b"/stage/lib/modules/3.10.108/kernel/drivers/net/wireless/sc2331/sprdwl.ko \
         "$b"/stage/lib/modules/3.10.108/kernel/drivers/staging/zram/zram.ko \
         "$b"/stage/lib/modules/3.10.108/kernel/drivers/bluetooth/hci_uart.ko; do
    name=$(basename "$k" .ko)
    printf '%s  %s.ko\n' "$(sha256sum "$k" | cut -d ' ' -f1)" "$name" >> "$out/module-sha256sums"
    modinfo "$k" > "$out/$name.modinfo"
    modprobe --dump-modversions "$k" > "$out/$name-imports.tsv"
    uv run --no-project /kd/scripts/compare-modversions.py "$out/$name-imports.tsv" "$b/Module.symvers" "$out/$name-crcs.json"
    uv run --no-project python -c 'import json,sys; r=json.load(open(sys.argv[1])); assert not r["mismatches"],r["mismatches"]' "$out/$name-crcs.json"
done
cd "$out"
sha256sum boot.img zImage dt.img dt-rebuilt.img modules-3.10.108.tar.gz .config Module.symvers > SHA256SUMS
