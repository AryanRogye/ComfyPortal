#!/bin/zsh

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
DEVICE_NAME=${1:-HomeLGTV}
COMMAND_PATH="/tmp/huluportaltv-media-command.json"
RESULT_PATH="/tmp/huluportaltv-media-command-result.json"
REQUEST_ID="probe-$(date +%s)-$RANDOM"
PAYLOAD=$(printf '{"requestId":"%s","type":"probe"}' "$REQUEST_ID")

cd "$SCRIPT_DIR"

source "$HOME/.nvm/nvm.sh"
nvm use >/dev/null

NODE_BIN=$(command -v node)
ARES_NOVACOM_BIN=$(command -v ares-novacom)
ARES_BIN_DIR=$(dirname "$(realpath "${ARES_NOVACOM_BIN}")")
ARES_NOVACOM_JS="${ARES_BIN_DIR}/ares-novacom.js"

"$NODE_BIN" "$ARES_NOVACOM_JS" -d "$DEVICE_NAME" -r \
    "sh -lc 'printf \"%s\" '\''${PAYLOAD}'\'' > ${COMMAND_PATH}; for i in 1 2 3 4 5 6 7 8 9 10; do if [ -f ${RESULT_PATH} ] && grep -q \"${REQUEST_ID}\" ${RESULT_PATH}; then cat ${RESULT_PATH}; exit 0; fi; sleep 1; done; cat ${RESULT_PATH} 2>/dev/null || echo \"{\\\"returnValue\\\":false,\\\"errorText\\\":\\\"No probe command result written\\\"}\"'"
