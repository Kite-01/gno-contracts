package tusd

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

func TestFaucet(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))

	Faucet(cross(cur))
	uassert.Equal(t, int64(FaucetAmount), BalanceOf(alice))
	uassert.AbortsWithMessage(t, cur, "tusd: come back tomorrow", func() { Faucet(cross(cur)) })

	testing.SkipHeights(17_281)
	Faucet(cross(cur))
	uassert.Equal(t, int64(2*FaucetAmount), BalanceOf(alice))
}

func TestMint(cur realm, t *testing.T) {
	bob := testutils.TestAddress("bob")
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, "tusd: only the deployer can mint", func() { Mint(cross(cur), bob, 1) })

	testing.SetRealm(testing.NewUserRealm(address("g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47")))
	Mint(cross(cur), bob, 5)
	uassert.Equal(t, int64(5), BalanceOf(bob))
}
