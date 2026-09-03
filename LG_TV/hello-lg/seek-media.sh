#!/bin/zsh

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
DELTA_SECONDS=${1:-15}
DEVICE_NAME=${2:-HomeLGTV}
MEDIA_ID=${3:-}
COMMAND_PATH="/tmp/huluportaltv-media-command.json"
RESULT_PATH="/tmp/huluportaltv-media-command-result.json"
REQUEST_ID="seek-$(date +%s)-$RANDOM"

cd "$SCRIPT_DIR"

source "$HOME/.nvm/nvm.sh"
nvm use >/dev/null

NODE_BIN=$(command -v node)
ARES_NOVACOM_BIN=$(command -v ares-novacom)
ARES_BIN_DIR=$(dirname "$(realpath "${ARES_NOVACOM_BIN}")")
ARES_NOVACOM_JS="${ARES_BIN_DIR}/ares-novacom.js"

if [[ -n "$MEDIA_ID" ]]; then
    COMMAND_JSON=$(printf '{"requestId":"%s","type":"seekBy","payload":{"deltaSeconds":%s,"mediaId":"%s"}}' "$REQUEST_ID" "$DELTA_SECONDS" "$MEDIA_ID")
else
    COMMAND_JSON=$(printf '{"requestId":"%s","type":"seekBy","payload":{"deltaSeconds":%s}}' "$REQUEST_ID" "$DELTA_SECONDS")
fi

"$NODE_BIN" "$ARES_NOVACOM_JS" -d "$DEVICE_NAME" -r \
    "sh -lc 'printf \"%s\" '\''${COMMAND_JSON}'\'' > ${COMMAND_PATH}; for i in 1 2 3 4 5 6 7 8 9 10; do if [ -f ${RESULT_PATH} ] && grep -q \"${REQUEST_ID}\" ${RESULT_PATH}; then cat ${RESULT_PATH}; exit 0; fi; sleep 1; done; cat ${RESULT_PATH} 2>/dev/null || echo \"{\\\"returnValue\\\":false,\\\"errorText\\\":\\\"No seek command result written\\\"}\"'"
