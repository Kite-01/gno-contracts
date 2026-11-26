# Contributing

Thanks for helping with Kite. This repo holds the Gno.land half of its on-chain code: the realm that receives, swaps, settles and refunds each payment, and the package that encodes transfers. Because the realm holds funds, changes here get more scrutiny than elsewhere, and tests are not optional.

Found a security issue? Don't open an issue or pull request; follow [SECURITY.md](SECURITY.md).

## Before you start

For anything beyond a small fix, open an issue first and describe the change. Realm changes affect every Kite server that uses them, so it's worth agreeing on the approach before you write it.

## Setup

You need Go, and the gno CLI built from [gnolang/gno](https://github.com/gnolang/gno) (CI pins the commit in `.github/workflows/ci.yml`). Then:

```sh
export GNOROOT=<your gnolang/gno checkout>
./sh_scripts/test.sh      # gno fmt, gno lint and gno test
```

## Making a change

1. Fork the repo and branch from `main`.
2. Make the change, with tests that fail without it: `p/kite/kite_test.gno` for the encoding and validation, `r/kite/kite_test.gno` for settling, swaps, refunds and recovery.
3. Keep the interface stable where you can. Say so in the pull request if a change touches:
   - the realm's functions, their arguments, the `kite: ` errors or the events: the [server](https://github.com/Kite-01/server) calls and parses them;
   - `Transfer`, its encoding or the subpath: it changes every deposit address, so the fixed vectors and the server's `kiteGnoContract` test must change together;
   - `testing/gnoswap/router`: its `ExactInSwapRoute` must keep GnoSwap's signature.
4. Run `./sh_scripts/test.sh`; it must pass.
5. Open a pull request saying what changed and why. Link the issue if there is one.

Write comments only where the code can't explain itself, such as an invariant or why steps run in a given order.

## License

By contributing, you agree your contributions are licensed under the [MIT License](LICENSE).
