#!/usr/bin/env bash
# Submits p/kite, r/tusd and r/kite under the deployer's namespace, waits for them to be enabled, then grants the operator. 
# Safe to multiple times.
source "$(dirname "$0")/_lib.sh"

: "${GNO_KEY:?the gnokey key name of the deployer}"
: "${OPERATOR:?the g1 address of the Kite server operator}"
NS="$(key_address "$GNO_KEY")"
[[ -n "$NS" ]] || die "no key $GNO_KEY in gnokey"

confirm "Deploy Kite on $CHAIN_ID under gno.land/r/$NS, with operator $OPERATOR?"

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
cp -r "$ROOT/p" "$ROOT/r" "$BUILD"
grep -rl "$DEV_NS" "$BUILD" | xargs perl -pi -e "s/$DEV_NS/$NS/g"
find "$BUILD" -name '*_test.gno' -delete

enabled() { [[ -n "$(qeval "$1")" ]]; }
awaiting() { abci_query vm/qinertpaths "$1" | grep -qxF "$1"; }

submit() {
  local dir="$1" path="$2" probe="$3"
  if enabled "$path.$probe"; then
    echo "$path is enabled"
  elif awaiting "$path"; then
    echo "$path is awaiting approval"
  else
    tx addpkg -pkgdir "$BUILD/$dir" -pkgpath "$path" -max-deposit "${MAX_DEPOSIT:-100000000ugnot}"
  fi
}

submit p/kite "gno.land/p/$NS/kite" 'Version'
submit r/tusd "gno.land/r/$NS/tusd" 'TotalSupply()'
submit r/kite "gno.land/r/$NS/kite" 'Admin()'

WAIT_MINUTES="${WAIT_MINUTES:-10}"

pending() {
  enabled "gno.land/p/$NS/kite.Version" || echo "gno.land/p/$NS/kite"
  enabled "gno.land/r/$NS/tusd.TotalSupply()" || echo "gno.land/r/$NS/tusd"
  enabled "gno.land/r/$NS/kite.Admin()" || echo "gno.land/r/$NS/kite"
}

echo "waiting up to $WAIT_MINUTES minutes for the packages to be enabled"
waiting="$(pending)"

for _ in $(seq 1 $((WAIT_MINUTES * 12))); do
  [[ -z "$waiting" ]] && break
  sleep 5
  waiting="$(pending)"
done

if [[ -n "$waiting" ]]; then
  echo
  echo "Still awaiting approval (p/kite has to be enabled before r/kite):"
  echo "$waiting" | sed 's/^/  /'
  echo "Run this script again once they're enabled: it submits nothing twice, and then grants the operator."
  exit 0
fi

REALM="gno.land/r/$NS/kite"
if qeval "$REALM.IsOperator(\"$OPERATOR\")" | grep -q true; then
  echo "$OPERATOR is already an operator"
else
  call "$REALM" GrantOperator "$OPERATOR"
fi

record ".chainId = \"$CHAIN_ID\" | .kite = \"$REALM\" | .package = \"gno.land/p/$NS/kite\" | .tusd = \"gno.land/r/$NS/tusd.tUSD\" | .admin = \"$NS\" | .operators = ((.operators // []) + [\"$OPERATOR\"] | unique)"
echo "Kite is at $REALM"
