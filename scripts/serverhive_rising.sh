#!/usr/bin/env bash
# End-to-end ServerHive launcher for rising on Redmi Note 13 Pro+ 5G (zircon).
# Usage: bash serverhive_rising.sh [path-to-zircon_device_tree_ready_fixed.zip] [userdebug|user] [manifest-branch]
set -euo pipefail

DT_ZIP="${1:-$(ls -1 "${HOME}"/zircon_device_tree_ready_fixed.zip "${PWD}"/zircon_device_tree_ready_fixed.zip 2>/dev/null | head -n1 || true)}"
VARIANT="${2:-userdebug}"
BRANCH="${3:-seventeen}"
WORK_DIR="${HOME}/rising"

if [ -z "$DT_ZIP" ] || [ ! -f "$DT_ZIP" ]; then
    echo "Error: Pass path to zircon_device_tree_ready_fixed.zip as first argument."
    exit 1
fi
DT_ZIP="$(cd "$(dirname "$DT_ZIP")" && pwd)/$(basename "$DT_ZIP")"

mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

if [ ! -f build/envsetup.sh ]; then
    echo "=== Initializing rising (${BRANCH}) manifest ==="
    repo init -u https://github.com/RisingOS-Revived/android -b "$BRANCH" --git-lfs
    echo "=== Syncing rising source (auto-scaled, no -j per ServerHive guide) ==="
    repo sync -c --no-clone-bundle --no-tags
fi

unzip -o "$DT_ZIP" -d "$WORK_DIR"
bash "${WORK_DIR}/scripts/vps_setup_and_build.sh" rising "$VARIANT"
