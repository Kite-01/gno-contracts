#!/usr/bin/env bash
# Adds full-range liquidity to the deployed wugnot/tUSD pool, in the pool's current ratio.
source "$(dirname "$0")/_lib.sh"

: "${GNO_KEY:?the gnokey key name of the deployer}"
NS="$(key_address "$GNO_KEY")"
[[ -n "$NS" ]] || die "no key $GNO_KEY in gnokey"
[[ -f "$DEPLOYMENT" ]] || die "nothing deployed on $CHAIN_ID"

ADD_GNOT="${ADD_GNOT:-100}"
ADD_TUSD="${ADD_TUSD:-$(python3 -c "print(int(float('$ADD_GNOT') * 1.05 * 10**6))")}"

POOL="$(jq -r '.pool // empty' "$DEPLOYMENT")"
[[ -n "$POOL" ]] || die "no pool recorded in $DEPLOYMENT"
[[ "$POOL" == *"/wugnot.wugnot:"* ]] || die "unexpected pool: $POOL"

TUSD_KEY="${POOL%%:*}"
TUSD_REALM="${TUSD_KEY%.*}"
WUGNOT_KEY="${POOL#*:}"; WUGNOT_KEY="${WUGNOT_KEY%%:*}"
WUGNOT_REALM="${WUGNOT_KEY%.*}"
FEE="${POOL##*:}"
POOL_ADDR="g1dexaf6aqkkyr9yfy9d5up69lsn7ra80af34g5v"
POSITION_ADDR="g1y3uyaa63sjxvah2cx3c2usavwvx97kl8m2v7ye"

int() { qeval "$1" | grep -oE '[0-9]+' | head -1 | grep . || echo 0; }
balance() { int "$1.BalanceOf(\"$NS\")"; }
allowance() { int "$1.Allowance(\"$NS\", \"$2\")"; }
approve() {
  if (( $(allowance "$1" "$2") < $3 )); then call "$1" Approve "$2" "$3"; fi
}
deadline() { echo $(( $(date +%s) + 1800 )); }

ADD_GNOT_U=$(( ADD_GNOT * 1000000 ))
ADD_TUSD_U=$(( ADD_TUSD * 1000000 ))

confirm "Add $ADD_GNOT GNOT and up to $ADD_TUSD tUSD of full-range liquidity to $POOL?"

short_tusd=$(( ADD_TUSD_U - $(balance "$TUSD_REALM") ))
if (( short_tusd > 0 )); then call "$TUSD_REALM" Mint "$NS" "$short_tusd"; fi

short_wugnot=$(( ADD_GNOT_U - $(balance "$WUGNOT_REALM") ))
if (( short_wugnot > 0 )); then SEND="${short_wugnot}ugnot" call "$WUGNOT_REALM" Deposit; fi

for spender in "$POOL_ADDR" "$POSITION_ADDR"; do
  approve "$WUGNOT_REALM" "$spender" "$ADD_GNOT_U"
  approve "$TUSD_REALM" "$spender" "$ADD_TUSD_U"
done

call gno.land/r/gnoswap/position Mint "$TUSD_KEY" "$WUGNOT_KEY" "$FEE" -887220 887220 \
  "$ADD_TUSD_U" "$ADD_GNOT_U" 0 0 "$(deadline)" "$NS" ""
