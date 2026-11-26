# AGENTS.md

Notes for AI agents working in this repository. Start with the [README](README.md).

## Commands

```sh
export GNOROOT=<gnolang/gno checkout>
./sh_scripts/test.sh
./sh_scripts/status.sh
```

## Rules

- **Addresses**: changing `Transfer`, its encoding or the subpath changes every deposit address and strands open transfers. Update the vectors in `p/kite/kite_test.gno`, and tell the user that the server's `src/shared/__tests__/kiteGnoContract.test.ts` pins the same ones.
- **Interface**: function names, error messages and events are what `src/shared/kiteGnoContract.ts` in Kite-01/server reads. Keep them, or say what breaks.
- **Test doubles**: `testing/` holds a stand-in for GnoSwap's router, at its import path, and a test token. Keep the stand-in's `ExactInSwapRoute` signature identical to GnoSwap's, and never deploy `testing/`.
- **Namespace**: keep the placeholder `g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47` in the source; `deploy.sh` replaces it.
- **Secrets**: never commit keys or mnemonics. Scripts sign with gnokey (`GNO_KEY`).
- **Don't send transactions** (`deploy.sh`, `pool.sh`) unless the user asks. Testnet only.
- **Style**: `gno fmt`, and sparse comments.
