#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEV_NS="g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47"
CHAIN_ID="${GNO_CHAIN_ID:-onyx-1}"
REMOTE="${GNO_REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
DEPLOYMENT="$ROOT/deployments/$CHAIN_ID.json"

die() { echo "error: $*" >&2; exit 1; }

key_address() {
  gnokey list | awk -v k="$1" '$2 == k { gsub(/[(),]/, "", $0); for (i = 1; i <= NF; i++) if ($i ~ /^addr:/) { print $(i+1); exit } }'
}

b64() { python3 -c 'import base64,sys; sys.stdout.write(base64.b64encode(sys.stdin.buffer.read()).decode())'; }
unb64() { python3 -c 'import base64,sys; sys.stdout.buffer.write(base64.b64decode(sys.stdin.read()))'; }

abci_query() {
  curl -sf --max-time 20 --retry 4 --retry-delay 2 --retry-all-errors "$REMOTE" -H 'content-type: application/json' \
    -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"abci_query\",\"params\":{\"path\":\"$1\",\"data\":\"$(printf '%s' "$2" | b64)\"}}" |
    jq -r 'select(.result.response.ResponseBase.Error == null) | .result.response.ResponseBase.Data // empty' | unb64
}

qeval() { abci_query vm/qeval "$1"; }

confirm() {
  [[ "${YES:-}" == "1" ]] && return
  read -r -p "$1 [y/N] " answer
  [[ "$answer" == "y" ]] || die "aborted"
}

tx() {
  local kind="$1"; shift
  if [[ -z "${GNOKEY_PASSWORD:-}" ]]; then
    read -rsp "gnokey password: " GNOKEY_PASSWORD
    echo
  fi
  printf '%s\n' "$GNOKEY_PASSWORD" | gnokey maketx "$kind" -insecure-password-stdin \
    -gas-fee "${GAS_FEE:-1000000ugnot}" -gas-wanted "${GAS_WANTED:-300000000}" \
    ${SEND:+-send "$SEND"} -broadcast -chainid "$CHAIN_ID" -remote "$REMOTE" "$@" "$GNO_KEY"
}

call() {
  local pkg="$1" fn="$2"; shift 2
  local args=()
  for arg in "$@"; do args+=(-args "$arg"); done
  
  tx call -pkgpath "$pkg" -func "$fn" ${args[@]+"${args[@]}"}
}

record() {
  [[ -f "$DEPLOYMENT" ]] || echo '{}' > "$DEPLOYMENT"
  jq "$1" "$DEPLOYMENT" > "$DEPLOYMENT.tmp" && mv "$DEPLOYMENT.tmp" "$DEPLOYMENT"
}
