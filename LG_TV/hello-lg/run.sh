#!/bin/zsh

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
DEVICE_NAME=${1:-HomeLGTV}
APP_ID="com.aryanrogye.app.huluportaltv"
PACKAGE_NAME="${APP_ID}_1.0.0_all.ipk"

cd "$SCRIPT_DIR"

if [[ -f "$HOME/.nvm/nvm.sh" ]]; then
    source "$HOME/.nvm/nvm.sh"
else
    echo "Missing ~/.nvm/nvm.sh"
    exit 1
fi

nvm use >/dev/null

NODE_BIN=$(command -v node)
ARES_INSTALL_BIN=$(command -v ares-install)

if [[ -z "${NODE_BIN}" || -z "${ARES_INSTALL_BIN}" ]]; then
    echo "Missing required tools: node or ares-install"
    exit 1
fi

ARES_BIN_DIR=$(dirname "$(realpath "${ARES_INSTALL_BIN}")")
ARES_PACKAGE_JS="${ARES_BIN_DIR}/ares-package.js"
ARES_INSTALL_JS="${ARES_BIN_DIR}/ares-install.js"
ARES_LAUNCH_JS="${ARES_BIN_DIR}/ares-launch.js"

for tool in "$ARES_PACKAGE_JS" "$ARES_INSTALL_JS" "$ARES_LAUNCH_JS"; do
    if [[ ! -f "$tool" ]]; then
        echo "Missing LG CLI tool: $tool"
        exit 1
    fi
done

echo "Using node: $("$NODE_BIN" -v)"
echo "Using device: ${DEVICE_NAME}"

echo "Packaging app..."
"$NODE_BIN" "$ARES_PACKAGE_JS" . media-probe-service

echo "Installing app..."
"$NODE_BIN" "$ARES_INSTALL_JS" -d "$DEVICE_NAME" "$PACKAGE_NAME"

echo "Launching app..."
"$NODE_BIN" "$ARES_LAUNCH_JS" -d "$DEVICE_NAME" "$APP_ID"

echo "Done."
