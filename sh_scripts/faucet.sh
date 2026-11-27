#!/usr/bin/env bash
# Claims 1,000 tUSD from the faucet, once a day per address.
source "$(dirname "$0")/_lib.sh"

: "${GNO_KEY:?the gnokey key name to claim with}"
: "${TUSD:?the tUSD realm, like gno.land/r/<deployer>/tusd}"
ADDR="$(key_address "$GNO_KEY")"
[[ -n "$ADDR" ]] || die "no key $GNO_KEY in gnokey"

GAS_WANTED="${GAS_WANTED:-10000000}" GAS_FEE="${GAS_FEE:-10000ugnot}" call "$TUSD" Faucet
echo "$ADDR now holds $(qeval "$TUSD.BalanceOf(\"$ADDR\")") tUSD units (1 tUSD = 1000000)"
