#!/usr/bin/env bash
source "$(dirname "$0")/_lib.sh"

[[ -f "$DEPLOYMENT" ]] || die "nothing deployed on $CHAIN_ID"
REALM="$(jq -r .kite "$DEPLOYMENT")"

echo "realm:  $REALM"
echo "admin:  $(qeval "$REALM.Admin()")"

for op in $(jq -r '.operators[]' "$DEPLOYMENT") "$@"; do
  echo "operator $op: $(qeval "$REALM.IsOperator(\"$op\")")"
done

POOL="$(jq -r '.pool // empty' "$DEPLOYMENT")"
[[ -n "$POOL" ]] && echo "pool $POOL: liquidity $(qeval "gno.land/r/gnoswap/pool.GetLiquidity(\"$POOL\")")"
