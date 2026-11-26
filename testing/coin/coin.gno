package coin

import (
	"gno.land/p/nt/grc20/v0"
	"gno.land/r/nt/grc20reg/v0"
)

var (
	Token      *grc20.Token
	ledger     *grc20.PrivateLedger
	userTeller grc20.Teller
)

func init(cur realm) {
	Token, ledger = grc20.NewToken("Coin", "COIN", 6, 0, cur)
	userTeller = ledger.CallerTeller()
	grc20reg.Register(cross(cur), Token, "")
}

func BalanceOf(owner address) int64 {
	return userTeller.BalanceOf(owner)
}

func Allowance(owner, spender address) int64 {
	return userTeller.Allowance(owner, spender)
}

func Faucet(cur realm) {
	if err := ledger.Mint(cur.Previous().Address(), 10_000_000); err != nil {
		panic(err.Error())
	}
}

func Transfer(cur realm, to address, amount int64) {
	if err := userTeller.Transfer(0, cur, to, amount); err != nil {
		panic(err.Error())
	}
}
