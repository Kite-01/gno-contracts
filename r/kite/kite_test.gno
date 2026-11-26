package kite

import (
	"chain"
	"chain/banker"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	k "gno.land/p/g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47/kite"
	"gno.land/r/g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47/tusd"
	"gno.land/r/gnoswap/router"
	"gno.land/r/kitetest/coin"
)

var (
	deployer = address("g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47")
	operator = testutils.TestAddress("operator")
	merchant = testutils.TestAddress("merchant")
	kiteFee  = testutils.TestAddress("kitefee")
	appFee   = testutils.TestAddress("appfee")
	customer = testutils.TestAddress("customer")
	stranger = testutils.TestAddress("stranger")
	tusdKey  = "gno.land/r/g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47/tusd.tUSD"
	nextID   = 0
)

func newTransfer(token string, amount int64, fees ...k.Fee) (k.Transfer, string) {
	nextID++

	t := k.Transfer{
		ID:        ufmtID(nextID),
		Token:     token,
		Amount:    amount,
		Settle:    token,
		MinOut:    amount,
		Recipient: merchant,
		Fees:      fees,
		Refund:    customer,
		ExpiresAt: time.Now().Unix() + 600,
	}

	return t, t.Encode()
}

func ufmtID(n int) string {
	s := "00000000000000000000000000000000" + itoa(int64(n))
	return s[len(s)-32:]
}

func gnot(addr address) int64 {
	return banker.NewReadonlyBanker().GetCoin(addr, "ugnot")
}

func setup(cur realm) {
	testing.SetRealm(testing.NewUserRealm(deployer))
	GrantOperator(cross(cur), operator)
}

func TestAdmin(cur realm, t *testing.T) {
	uassert.Equal(t, deployer, Admin())
	testing.SetRealm(testing.NewUserRealm(stranger))
	uassert.AbortsWithMessage(t, cur, "kite: NotAdmin", func() { GrantOperator(cross(cur), stranger) })
	setup(cur)
	uassert.True(t, IsOperator(operator))
	uassert.False(t, IsOperator(stranger))
}

func TestPinnedDepositAddress(t *testing.T) {
	v := k.Transfer{
		ID: "6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b", Token: "ugnot", Amount: 1_000_000, Settle: "ugnot", MinOut: 1_000_000,
		Recipient: "g1d4jhycmgv9h8gh6lta047h6lta047h6lsu9czk",
		Fees:      []k.Fee{{"g1dd5hgetxv4j47h6lta047h6lta047h6lssult0", 2_500}, {"g1v9c8qen9v4047h6lta047h6lta047h6lq7p8ns", 7_500}},
		Refund:    "g1vd6hxar0d4jhyh6lta047h6lta047h6lws58ht", ExpiresAt: 1767225600,
	}

	uassert.Equal(t, "g1vlddy9d5qm9wt78tkk57xvxge8r767yklum3j4", DepositAddress(v.Encode()).String())
}

func TestSettlePrefundedGnot(cur realm, t *testing.T) {
	setup(cur)

	tr, enc := newTransfer("ugnot", 1_000_000, k.Fee{kiteFee, 30_000}, k.Fee{appFee, 10_000})
	dep := DepositAddress(enc)
	testing.IssueCoins(dep, chain.Coins{{"ugnot", 1_000_000}})

	testing.SetRealm(testing.NewUserRealm(stranger))
	uassert.AbortsWithMessage(t, cur, "kite: NotOperator", func() { Settle(cross(cur), enc) })

	testing.SetRealm(testing.NewUserRealm(operator))
	Settle(cross(cur), enc)
	uassert.Equal(t, int64(960_000), gnot(merchant))
	uassert.Equal(t, int64(30_000), gnot(kiteFee))
	uassert.Equal(t, int64(10_000), gnot(appFee))
	uassert.Equal(t, int64(0), gnot(dep))
	uassert.Equal(t, Settled, Status(enc))
	uassert.Equal(t, Settled, StatusOf(tr.Hash()))
	uassert.AbortsWithMessage(t, cur, "kite: NotOpen", func() { Settle(cross(cur), enc) })
	uassert.AbortsWithMessage(t, cur, "kite: NotOpen", func() { Refund(cross(cur), enc) })
}

func TestSettleGRC20WithExcess(cur realm, t *testing.T) {
	setup(cur)

	_, enc := newTransfer(tusdKey, 50_000_000, k.Fee{kiteFee, 1_500_000})
	dep := DepositAddress(enc)

	testing.SetRealm(testing.NewUserRealm(customer))
	tusd.Faucet(cross(cur))
	before := tusd.BalanceOf(customer)
	tusd.Transfer(cross(cur), dep, 60_000_000)

	testing.SetRealm(testing.NewUserRealm(operator))
	Settle(cross(cur), enc)
	uassert.Equal(t, int64(48_500_000), tusd.BalanceOf(merchant))
	uassert.Equal(t, int64(1_500_000), tusd.BalanceOf(kiteFee))
	uassert.Equal(t, before-50_000_000, tusd.BalanceOf(customer))
	uassert.Equal(t, int64(0), tusd.BalanceOf(dep))
}

func TestUnderpaidAndExpired(cur realm, t *testing.T) {
	setup(cur)

	_, enc := newTransfer("ugnot", 1_000_000)
	dep := DepositAddress(enc)
	testing.IssueCoins(dep, chain.Coins{{"ugnot", 999_999}})

	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "kite: InsufficientPayment", func() { Settle(cross(cur), enc) })

	testing.SetRealm(testing.NewUserRealm(stranger))
	uassert.AbortsWithMessage(t, cur, "kite: NotExpired", func() { Refund(cross(cur), enc) })

	testing.SkipHeights(200)
	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "kite: Expired", func() { Settle(cross(cur), enc) })

	before := gnot(customer)
	testing.SetRealm(testing.NewUserRealm(stranger))
	Refund(cross(cur), enc)
	uassert.Equal(t, before+999_999, gnot(customer))
	uassert.Equal(t, Refunded, Status(enc))
}

func TestRefundByOperator(cur realm, t *testing.T) {
	setup(cur)

	_, enc := newTransfer("ugnot", 1_000_000)
	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "kite: NothingToRefund", func() { Refund(cross(cur), enc) })

	testing.IssueCoins(DepositAddress(enc), chain.Coins{{"ugnot", 400_000}})
	before := gnot(customer)
	Refund(cross(cur), enc)
	uassert.Equal(t, before+400_000, gnot(customer))
}

func TestRecover(cur realm, t *testing.T) {
	setup(cur)

	_, enc := newTransfer("ugnot", 1_000_000)
	dep := DepositAddress(enc)
	testing.IssueCoins(dep, chain.Coins{{"ugnot", 1_000_000}})

	payer := testutils.TestAddress("recover-payer")
	testing.SetRealm(testing.NewUserRealm(payer))
	tusd.Faucet(cross(cur))
	tusd.Transfer(cross(cur), dep, 5_000_000)

	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "kite: RecoveryNotAllowed", func() { Recover(cross(cur), enc, "ugnot", "") })
	Recover(cross(cur), enc, tusdKey, stranger.String())
	uassert.Equal(t, int64(5_000_000), tusd.BalanceOf(stranger))
	uassert.AbortsWithMessage(t, cur, "kite: NothingToRecover", func() { Recover(cross(cur), enc, tusdKey, "") })

	Settle(cross(cur), enc)
	testing.IssueCoins(dep, chain.Coins{{"ugnot", 250_000}})
	before := gnot(customer)
	Recover(cross(cur), enc, "ugnot", "")
	uassert.Equal(t, before+250_000, gnot(customer))

	testing.SetRealm(testing.NewUserRealm(stranger))
	uassert.AbortsWithMessage(t, cur, "kite: NotOperator", func() { Recover(cross(cur), enc, "ugnot", "") })
}

func TestRejectsTampering(cur realm, t *testing.T) {
	setup(cur)

	tr, enc := newTransfer("ugnot", 1_000_000)
	testing.IssueCoins(DepositAddress(enc), chain.Coins{{"ugnot", 1_000_000}})

	// redirecting the payout changes the deposit address, which holds nothing
	tr.Recipient = stranger
	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "kite: InsufficientPayment", func() { Settle(cross(cur), tr.Encode()) })
	uassert.AbortsWithMessage(t, cur, "kite: InvalidTransfer: malformed transfer", func() { Settle(cross(cur), "nope") })
}

func TestRender(cur realm, t *testing.T) {
	setup(cur)

	tr, enc := newTransfer("ugnot", 1_000_000)
	uassert.True(t, len(Render("t/"+tr.Hash())) > 0)
	testing.IssueCoins(DepositAddress(enc), chain.Coins{{"ugnot", 1_000_000}})
	testing.SetRealm(testing.NewUserRealm(operator))
	Settle(cross(cur), enc)
	uassert.NotEqual(t, "", Render(""))
	uassert.NotEqual(t, "", Render("t/"+tr.Hash()))
}

const fooKey = "gno.land/r/kitetest/coin.COIN"

func swapTransfer(amount, minOut int64, fees ...k.Fee) (k.Transfer, string) {
	t, _ := newTransfer(fooKey, amount, fees...)
	t.Settle, t.MinOut = tusdKey, minOut
	t.Route = fooKey + ":" + tusdKey + ":3000"
	return t, t.Encode()
}

func fundRouter(cur realm) {
	testing.SetRealm(testing.NewUserRealm(deployer))
	tusd.Mint(cross(cur), chain.PackageAddress("gno.land/r/gnoswap/router"), 1_000_000_000)
}

func TestSettleWithSwap(cur realm, t *testing.T) {
	setup(cur)
	fundRouter(cur)

	router.SetRate(cross(cur), 2, 1)
	payer := testutils.TestAddress("swap-payer")
	_, enc := swapTransfer(5_000_000, 9_900_000, k.Fee{kiteFee, 100_000})
	dep := DepositAddress(enc)

	testing.SetRealm(testing.NewUserRealm(payer))
	coin.Faucet(cross(cur))
	coin.Transfer(cross(cur), dep, 5_000_123)
	merchantBefore := tusd.BalanceOf(merchant)
	feeBefore := tusd.BalanceOf(kiteFee)
	refundBefore := coin.BalanceOf(customer)

	testing.SetRealm(testing.NewUserRealm(operator))
	Settle(cross(cur), enc)

	uassert.Equal(t, merchantBefore+9_900_000, tusd.BalanceOf(merchant))
	uassert.Equal(t, feeBefore+100_000, tusd.BalanceOf(kiteFee))
	uassert.Equal(t, refundBefore+123, coin.BalanceOf(customer))
	uassert.Equal(t, int64(0), coin.BalanceOf(dep))
	uassert.Equal(t, int64(0), tusd.BalanceOf(dep))
	uassert.Equal(t, int64(0), coin.Allowance(dep, chain.PackageAddress("gno.land/r/gnoswap/router")))
	uassert.Equal(t, Settled, Status(enc))
}

func TestSwapBelowMinOutStaysOpen(cur realm, t *testing.T) {
	setup(cur)
	fundRouter(cur)

	router.SetRate(cross(cur), 1, 10)
	payer := testutils.TestAddress("slippage-payer")
	_, enc := swapTransfer(5_000_000, 9_900_000)
	dep := DepositAddress(enc)

	testing.SetRealm(testing.NewUserRealm(payer))
	coin.Faucet(cross(cur))
	coin.Transfer(cross(cur), dep, 5_000_000)

	testing.SetRealm(testing.NewUserRealm(operator))
	uassert.AbortsWithMessage(t, cur, "ExactIn: too few received", func() { Settle(cross(cur), enc) })
	uassert.Equal(t, Open, Status(enc))
	uassert.Equal(t, int64(5_000_000), coin.BalanceOf(dep))

	// the customer gets back what they paid, in the token they paid
	before := coin.BalanceOf(customer)
	Refund(cross(cur), enc)
	uassert.Equal(t, before+5_000_000, coin.BalanceOf(customer))
}
