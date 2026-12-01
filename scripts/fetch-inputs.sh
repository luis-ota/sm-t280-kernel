#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
kd=$(dirname "$here")
mkdir -p "$kd/downloads/dtbtool" "$kd/downloads/moby"
curl -fL --output "$kd/downloads/dtbtool/dtbtool-sprd-v1.1.2.tar.gz" \
  https://gitlab.com/Grimler/dtbtool-sprd/-/archive/v1.1.2/dtbtool-sprd-v1.1.2.tar.gz
printf '%s  %s\n' \
  3fe3398bf89a12f47b2dc409912dfac88413467e09af66244dcf359a30a220f5c44413458566f7d762bc4cfcbf1d3404dd74160617df8ef020fa383e53017c82 \
  "$kd/downloads/dtbtool/dtbtool-sprd-v1.1.2.tar.gz" | sha512sum -c -
curl -fL --output "$kd/downloads/moby/check-config.sh" \
  https://raw.githubusercontent.com/moby/moby/master/contrib/check-config.sh
printf '%s  %s\n' \
  07dd6666c6f1edb3c8f6e534aeb0926683967e4dca358c4e7df53582713f7f4d \
  "$kd/downloads/moby/check-config.sh" | sha256sum -c -
# Fail if master changed; review changes and explicitly update this pin before accepting a new checker.
