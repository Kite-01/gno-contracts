#!/usr/bin/env bash
# Mints tUSD to an address, as the deployer.
source "$(dirname "$0")/_lib.sh"

: "${GNO_KEY:?the gnokey key name of the deployer}"
: "${TO:?the g1 address to mint to}"
AMOUNT="${AMOUNT:-1000}"
[[ "$AMOUNT" =~ ^[0-9]+$ ]] || die "AMOUNT is whole tUSD, like 1000"
NS="$(key_address "$GNO_KEY")"
[[ -n "$NS" ]] || die "no key $GNO_KEY in gnokey"
TUSD="gno.land/r/$NS/tusd"

GAS_WANTED="${GAS_WANTED:-10000000}" GAS_FEE="${GAS_FEE:-10000ugnot}" call "$TUSD" Mint "$TO" "$((AMOUNT * 1000000))"
echo "$TO now holds $(qeval "$TUSD.BalanceOf(\"$TO\")") tUSD units (1 tUSD = 1000000)"
