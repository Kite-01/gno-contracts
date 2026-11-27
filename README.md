# Kite Gno Contracts

The Gno.land realm behind [Kite](https://github.com/Kite-01/server), an open-source crypto payment processor. Each payment gets its own address, known before anyone pays. The customer sends GNOT or a GRC20 token to it, and Kite's operator settles it to the merchant with fees, or refunds the customer.

## How it works

A Kite server creates a transfer: the token paid, the amount, the token it settles in, who gets paid, the fees, a refund address and an expiry.

1. **Predict**: the transfer's deposit address is a sub-realm address of the Kite realm, `chain.DerivePkgSubAddr(realm, "t/" + sha256(transfer))`. Anyone can compute it offline, and nothing happens on-chain.
2. **Pay**: the customer sends to that address: a bank `MsgSend` of `ugnot`, or the token's own `Transfer` for a GRC20. Nothing needs to exist there first.
3. **Settle**: the operator calls `Settle(transfer)`. The realm recomputes the hash, mints the sub-realm identity with `cur.Sub("t/<hash>")` and, as that address:
   - checks it holds at least `amount`;
   - returns anything above `amount` to the refund address;
   - swaps exactly `amount` through GnoSwap, only if the customer paid another token than the settlement token;
   - pays each fee, in the settlement token;
   - sends the rest to the merchant.
4. **Refund**: `Refund(transfer)` returns everything the deposit holds to the refund address. Before the expiry only an operator can call it. After it anyone can, so a customer never waits on a server.
5. **Recover**: `Recover(transfer, token, destination)` sends a token left behind, like a late payment, to `destination` or the refund address.

A transfer that's never paid costs nothing. Every call is a single transaction: it happens in full or not at all.

### Why the operator can't redirect funds

The deposit address commits to every field of the transfer. `Settle` and `Refund` take the transfer itself, not an address, and derive the sub-realm from its hash. Change the merchant, a fee or the refund address and it's a different address, one that holds nothing.

### Swaps

When the customer pays a GRC20 other than the settlement token, `Settle` swaps it on GnoSwap as the deposit address: it approves GnoSwap's router (`gno.land/r/gnoswap/router`) for exactly `amount`, calls `ExactInSwapRoute` with the transfer's route and `min_out`, and measures what arrived on the deposit's own balance. Below `min_out`, the whole call fails and the transfer stays open, to be settled again or refunded in the token paid.

GNOT can't be swapped by a realm: `wugnot`'s `Deposit` and `Withdraw` only accept a user's own transaction, and GnoSwap only trades `wugnot`. So a transfer that swaps is paid and settled in GRC20s, `wugnot` included, and a transfer paid in GNOT settles in GNOT.

The tests run against a stand-in for the router, in `testing/gnoswap/router`, at the router's import path. It is never deployed: on chain the realm calls GnoSwap's own.

### What it doesn't do

- **No mainnet yet.** Kite needs a dollar token with a GnoSwap pool, and mainnet has none.

## Packages

| Path                   | What it is                                                                                                            |
| ---------------------- | --------------------------------------------------------------------------------------------------------------------- |
| `gno.land/p/<ns>/kite` | `Transfer`, its canonical encoding, hash, subpath and deposit address. Other realms can import it to pay a Kite link. |
| `gno.land/r/<ns>/kite` | The realm: `Settle`, `Refund`, `Recover`, the operators, and `Render`.                                                |
| `gno.land/r/<ns>/tusd` | tUSD, a 6-decimal test dollar with a faucet (1,000 a day), registered in `grc20reg`. It has no value.                 |

`<ns>` is the deployer's `g1` address. The source uses the placeholder `g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47`, which `deploy.sh` replaces.

### `Transfer`

```text
kite1;id=<32 hex>;token=<ugnot or grc20reg key>;amount=<int>;settle=<token>;min_out=<int>;route=<GnoSwap route>;recipient=<g1>;fees=<g1>:<int>,…;refund=<g1>;expires=<unix seconds>
```

- `id` is the server's transfer uuid without dashes.
- `token` is paid, `settle` is paid out. When they're the same, `route` is empty and `min_out` equals `amount`.
- Otherwise `route` is a GnoSwap route from `token` to `settle`, `in:out:fee` hops joined by `*POOL*`, at most 3, between GRC20s, and `min_out` is the least the swap may return.
- At most 10 fees, in `settle`, each positive, their sum at most `min_out`.
- `Decode` only accepts the canonical encoding: no leading zeros, fields in this order, valid addresses. So a transfer has exactly one hash and one address.

`p/kite`'s test pins three vectors (a GNOT transfer with fees, a tUSD one, and one that swaps), and the server's `kiteGnoContract` test pins the same.

### Realm

| Function                                      | Who                           | What it does                                                                                                                                     |
| --------------------------------------------- | ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `Settle(transfer)`                            | operator                      | Refunds the excess, swaps if the transfer does, pays fees and the merchant. Fails until `amount` has arrived, after expiry, and below `min_out`. |
| `Refund(transfer)`                            | operator; anyone after expiry | Sends the whole deposit to the refund address.                                                                                                   |
| `Recover(transfer, token, destination)`       | operator                      | Sends all of `token` to `destination`, or the refund address if empty. Refused for the transfer's own token while it's open.                     |
| `Status(transfer)`, `StatusOf(hash)`          | view                          | `Open`, `Settled` or `Refunded`.                                                                                                                 |
| `DepositAddress(transfer)`                    | view                          | The address the customer pays.                                                                                                                   |
| `Admin()`, `IsOperator(addr)`                 | view                          | Roles.                                                                                                                                           |
| `GrantOperator`, `RevokeOperator`, `SetAdmin` | admin                         | The admin starts as the namespace's address, the deployer.                                                                                       |

`Render("")` lists recent transfers; `Render("t/<hash>")` shows one, at `gno.land/r/<ns>/kite:t/<hash>` in gnoweb.

Errors are panics prefixed `kite: `: `NotOperator`, `NotAdmin`, `InvalidTransfer: …`, `NotOpen`, `Expired`, `InsufficientPayment`, `NotExpired`, `NothingToRefund`, `RecoveryNotAllowed`, `NothingToRecover`, `SlippageExceeded`.

Events: `Settled`, `Swapped` (with `amount_in` and `amount_out`), `FeePaid` (with its `index` in the fees), `Refunded`, `ExcessRefunded` and `Recovered`, each with `transfer_id`, `deposit`, `to` and `amount`; `OperatorGranted`, `OperatorRevoked`, `AdminSet`.

## Development

Build the gno CLI from [gnolang/gno](https://github.com/gnolang/gno) (CI pins commit `702fe28`), and gnokey to deploy:

```sh
git clone https://github.com/gnolang/gno && cd gno
go build -o ~/bin/gno ./gnovm/cmd/gno
go build -o ~/bin/gnokey ./gno.land/cmd/gnokey
export GNOROOT=$PWD
```

```sh
./sh_scripts/test.sh            # gno fmt, gno lint and gno test
./sh_scripts/test.sh -v -run TestSettle
```

## Deploying on testnet

The scripts send to Onyx (`onyx-1`) unless `GNO_CHAIN_ID` and `GNO_REMOTE` say otherwise, refuse mainnet, and record what they did in `deployments/<chain id>.json`. `YES=1` skips the prompt.

1. **A deployer**: `gnokey add kite-deployer`, then get GNOT from [faucet.gno.land](https://faucet.gno.land). Its address is the namespace, and the realm's admin. Never commit keys.
2. **The operator**: the Kite server's Gno operator is the key of `KITE_OPERATOR_MNEMONIC` on `m/44'/118'/0'/0/0`; `gnokey add kite-operator --recover` imports it. Fund it too: it pays the gas of every settlement.
3. **Deploy**: `GNO_KEY=kite-deployer OPERATOR=<g1…> ./sh_scripts/deploy.sh`. Onyx runs the `inert` submission policy: a package is stored inert until an approver enables it. The script submits all three, then waits up to `WAIT_MINUTES` (10) for them to be enabled; `p/kite` has to be before `r/kite`, which imports it. If approval takes longer, run it again later: it never submits a package twice, and grants the operator once the realm is enabled. `vm/qinertpaths` lists what's still awaiting approval.
4. **The dollar pool**: `GNO_KEY=kite-deployer GNOT_USD=<price> ./sh_scripts/pool.sh` swaps about 30 GNOT for the 100 GNS GnoSwap charges to create a pool, creates `wugnot`/`tUSD` at 0.3% at that price, and adds 100 GNOT of full-range liquidity (`LIQUIDITY_GNOT`).
5. **Configure the server**: put `gno.land/r/<ns>/kite` in the `gno:onyx-1` chain config, and `tUSD` as its USD-pegged token. The server refuses a realm where its operator isn't one.
6. `./sh_scripts/status.sh` reads it all back.

To send tUSD for a test payment, `GNO_KEY=kite-deployer TO=<g1…> AMOUNT=1000 ./sh_scripts/mint.sh` mints it as the deployer. Anyone else can call `Faucet` on the realm for 1,000 tUSD a day.

The testnet can be reset. Run steps 3 and 4 again after one.

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup and tests. To report a vulnerability, follow [SECURITY.md](SECURITY.md) rather than opening an issue.

## License

[MIT](LICENSE)
