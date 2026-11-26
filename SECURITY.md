# Security policy

The Kite realm holds and moves funds, so we take reports seriously and will work with you to fix them.

## Reporting a vulnerability

Email [security@usekite.site](mailto:security@usekite.site) with:

- what the issue is and what an attacker could do with it
- the package or realm and the function involved, and the commit or deployed path you looked at
- steps or a test that reproduces it, if you have one

Please don't open a public issue, pull request or discussion about it, and don't exploit it on a live network beyond what's needed to show it exists.

## What happens next

- We reply within 3 working days to confirm we've received it.
- We keep you updated while we investigate and fix it.
- Once a fix is deployed, we publish the details and credit you, unless you'd rather stay anonymous.

## In scope

- `p/kite`, `r/kite` and `r/tusd`
- The deployments recorded under `deployments/`, and the sub-realm deposit addresses they derive
- The transfer encoding and `DepositAddress`: anything that lets two transfers share a deposit address, one transfer have two encodings, or anyone but the realm move a deposit's funds

`testing/` holds test doubles that are never deployed. Issues in GnoVM, gno.land, `grc20reg`, `wugnot` or GnoSwap should go to those projects, though we'd like to hear if one affects Kite.

## Known limits

These are by design; reports that only restate them are out of scope.

- `Recover` lets an operator send tokens that aren't the transfer's own anywhere, and the transfer's own token once it's closed.
- After expiry anyone can call `Refund`, which only ever pays the transfer's refund address.
- Swaps go through GnoSwap's router; `min_out` is the only protection against a moved price, and the server sets it.
- tUSD has no value: its faucet is open and the deployer can mint.
