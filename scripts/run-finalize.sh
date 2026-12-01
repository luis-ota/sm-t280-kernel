#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
kd=$(dirname "$here")
ref=$(dirname "$kd")
docker build -q -t tablet-kernel-alpine:3.21 -f "$here/Dockerfile" "$here" >/dev/null
docker run --rm -u "$(id -u):$(id -g)" -e UV_CACHE_DIR=/kd/build/uv-cache \
  -v "$ref:/ref:ro" -v "$kd:/kd" \
  tablet-kernel-alpine:3.21 sh /kd/scripts/finalize.sh
