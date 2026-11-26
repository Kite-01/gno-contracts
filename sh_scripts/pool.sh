#!/usr/bin/env bash
# Creates the wugnot/tUSD pool on GnoSwap: swaps GNOT for the 100 GNS creation fee, creates the pool at GNOT_USD and adds full-range liquidity.
source "$(dirname "$0")/_lib.sh"

: "${GNO_KEY:?the gnokey key name of the deployer}"
: "${GNOT_USD:?the price of 1 GNOT in tUSD, like 1.25}"
NS="$(key_address "$GNO_KEY")"
GNOT_FOR_GNS="${GNOT_FOR_GNS:-30}"
LIQUIDITY_GNOT="${LIQUIDITY_GNOT:-100}"
FEE=3000

WUGNOT="gno.land/r/gnoland/wugnot.wugnot"
GNS="gno.land/r/gnoswap/gns.GNS"
TUSD="gno.land/r/$NS/tusd.tUSD"
ROUTER_ADDR="g1vc883gshu5z7ytk5cdynhc8c2dh67pdp4cszkp"
POOL_ADDR="g1dexaf6aqkkyr9yfy9d5up69lsn7ra80af34g5v"
POSITION_ADDR="g1y3uyaa63sjxvah2cx3c2usavwvx97kl8m2v7ye"

[[ -n "$(qeval "gno.land/r/$NS/tusd.TotalSupply()")" ]] || die "deploy tUSD first"

read -r -d '' PLAN_PY <<'PY' || true
import sys
from decimal import Decimal, getcontext
getcontext().prec = 60
wugnot, tusd, price, gnot, fee = sys.argv[1:]
gnot_in = int(Decimal(gnot) * 10**6)
tusd_in = int(Decimal(gnot) * Decimal(price) * 10**6)
t0, t1 = sorted([wugnot, tusd])
p = Decimal(price) if t0 == wugnot else 1 / Decimal(price)
a0, a1 = (gnot_in, tusd_in) if t0 == wugnot else (tusd_in, gnot_in)
print(f"{t0}:{t1}:{fee}", t0, t1, int(p.sqrt() * 2**96), a0, a1, gnot_in, tusd_in)
PY
read -r POOL_PATH TOKEN0 TOKEN1 SQRT_PRICE AMOUNT0 AMOUNT1 GNOT_IN TUSD_IN <<<"$(python3 -c "$PLAN_PY" "$WUGNOT" "$TUSD" "$GNOT_USD" "$LIQUIDITY_GNOT" "$FEE")"

int() { qeval "$1" | grep -oE '[0-9]+' | head -1 | grep . || echo 0; }
balance() { int "$1.BalanceOf(\"$NS\")"; }
allowance() { int "$1.Allowance(\"$NS\", \"$2\")"; }
approve() {
  if (( $(allowance "$1" "$2") < $3 )); then call "$1" Approve "$2" "$3"; fi
}

deadline() { echo $(( $(date +%s) + 1800 )); }

WUGNOT_REALM=gno.land/r/gnoland/wugnot
GNS_REALM=gno.land/r/gnoswap/gns
TUSD_REALM="gno.land/r/$NS/tusd"
GNS_FEE=100000000
GNOT_FOR_GNS_U=$(( GNOT_FOR_GNS * 1000000 ))

exists=$(qeval "gno.land/r/gnoswap/pool.ExistsPoolPath(\"$POOL_PATH\")" | grep -c true || true)
if (( exists )) && (( $(int "gno.land/r/gnoswap/pool.GetLiquidity(\"$POOL_PATH\")") > 0 )); then
  echo "$POOL_PATH already exists, with liquidity"
  exit 0
fi

confirm "Spend up to $GNOT_FOR_GNS GNOT on GNS and $LIQUIDITY_GNOT GNOT of liquidity to create $POOL_PATH at $GNOT_USD tUSD per GNOT?"

need_gns=$(( exists ? 0 : GNS_FEE ))
wrap=$(( (( $(balance "$GNS_REALM") < need_gns )) ? GNOT_FOR_GNS_U : 0 ))
missing=$(( wrap + GNOT_IN - $(balance "$WUGNOT_REALM") ))

if (( missing > 0 )); then
  SEND="${missing}ugnot" call "$WUGNOT_REALM" Deposit
fi

if (( wrap > 0 )); then
  approve "$WUGNOT_REALM" "$ROUTER_ADDR" "$GNOT_FOR_GNS_U"
  call gno.land/r/gnoswap/router ExactInSwapRoute "$WUGNOT" "$GNS" "$GNOT_FOR_GNS_U" \
    "$WUGNOT:$GNS:3000" 100 "$GNS_FEE" "$(deadline)" ""
fi

if (( ! exists )); then
  approve "$GNS_REALM" "$POOL_ADDR" "$GNS_FEE"
  call gno.land/r/gnoswap/pool CreatePool "$TOKEN0" "$TOKEN1" "$FEE" "$SQRT_PRICE"
fi

short=$(( TUSD_IN - $(balance "$TUSD_REALM") ))
if (( short > 0 )); then call "$TUSD_REALM" Mint "$NS" "$short"; fi
for spender in "$POOL_ADDR" "$POSITION_ADDR"; do
  approve "$WUGNOT_REALM" "$spender" "$GNOT_IN"
  approve "$TUSD_REALM" "$spender" "$TUSD_IN"
done

call gno.land/r/gnoswap/position Mint "$TOKEN0" "$TOKEN1" "$FEE" -887220 887220 \
  "$AMOUNT0" "$AMOUNT1" 0 0 "$(deadline)" "$NS" ""

record ".pool = \"$POOL_PATH\" | .gnotUsd = \"$GNOT_USD\""
echo "Created $POOL_PATH"
