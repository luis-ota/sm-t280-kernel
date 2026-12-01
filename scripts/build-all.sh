#!/bin/sh
# End-to-end, local Docker-only build. Never contacts or modifies the tablet.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
sh "$here/fetch-inputs.sh"
sh "$here/build.sh" baseline
sh "$here/build.sh" docker
sh "$here/run-finalize.sh"
