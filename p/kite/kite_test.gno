package kite

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
	"gno.land/p/nt/urequire/v0"
)

const (
	realmPath = "gno.land/r/g1dd5hgetyv4m97h6lta047h6lta047h6lcxye47/kite"
	testToken = "gno.land/r/kitetest/token.KITE"
	foo       = "gno.land/r/demo/defi/foo20.FOO"
)

func vector() Transfer {
	return Transfer{
		ID:        "6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b",
		Token:     Native,
		Amount:    1_000_000,
		Settle:    Native,
		MinOut:    1_000_000,
		Recipient: "g1d4jhycmgv9h8gh6lta047h6lta047h6lsu9czk",
		Fees: []Fee{
			{"g1dd5hgetxv4j47h6lta047h6lta047h6lssult0", 2_500},
			{"g1v9c8qen9v4047h6lta047h6lta047h6lq7p8ns", 7_500},
		},
		Refund:    "g1vd6hxar0d4jhyh6lta047h6lta047h6lws58ht",
		ExpiresAt: 1767225600,
	}
}

func swapVector() Transfer {
	v := vector()
	v.Token, v.Amount, v.Settle, v.MinOut = foo, 5_000_000, testToken, 990_000
	v.Route = foo + ":" + testToken + ":3000"
	v.Fees = v.Fees[:1]
	return v
}

// the server's kiteGnoContract test pins the same vectors
func TestFixedVectors(t *testing.T) {
	v := vector()
	uassert.Equal(t, "kite1;id=6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b;token=ugnot;amount=1000000;settle=ugnot;min_out=1000000;route=;recipient=g1d4jhycmgv9h8gh6lta047h6lta047h6lsu9czk;fees=g1dd5hgetxv4j47h6lta047h6lta047h6lssult0:2500,g1v9c8qen9v4047h6lta047h6lta047h6lq7p8ns:7500;refund=g1vd6hxar0d4jhyh6lta047h6lta047h6lws58ht;expires=1767225600", v.Encode())
	uassert.Equal(t, "31be054e43d5db8aed10893d5fc3b695e1147361057e6945c21069a14616306c", v.Hash())
	uassert.Equal(t, "g1vlddy9d5qm9wt78tkk57xvxge8r767yklum3j4", v.DepositAddress(realmPath).String())

	v.Token, v.Settle, v.Fees = testToken, testToken, nil
	uassert.Equal(t, "65783e62a4a3f674fe19bfd0d5e214d956a753cf7ecb182bd66902dd2cf72b1c", v.Hash())
	uassert.Equal(t, "g180s3zzu902e6ajwgzr08j34yxqptrgz0xskg7v", v.DepositAddress(realmPath).String())

	s := swapVector()
	uassert.Equal(t, "901a541ec3b5842af92573dab8232c3a76496743b300ccbb2483f916dd59a42a", s.Hash())
	uassert.Equal(t, "g1h05r24cujv4exlq26d3cc3agg90xzzgln68c0t", s.DepositAddress(realmPath).String())
}

func TestDecodeRoundTrip(t *testing.T) {
	for _, v := range []Transfer{vector(), swapVector()} {
		got, err := Decode(v.Encode())
		urequire.NoError(t, err)
		uassert.Equal(t, v.Encode(), got.Encode())
	}
}

func TestDecodeRejects(t *testing.T) {
	enc := vector().Encode()
	cases := map[string]string{
		"empty":         "",
		"version":       strings.Replace(enc, "kite1", "kite2", 1),
		"leading zero":  strings.Replace(enc, "amount=1000000", "amount=01000000", 1),
		"plus sign":     strings.Replace(enc, "amount=1000000", "amount=+1000000", 1),
		"zero amount":   strings.Replace(enc, "amount=1000000;settle=ugnot;min_out=1000000", "amount=0;settle=ugnot;min_out=0", 1),
		"uppercase id":  strings.Replace(enc, "6f1c", "6F1C", 1),
		"zero id":       strings.Replace(enc, "6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b", "00000000000000000000000000000000", 1),
		"short id":      strings.Replace(enc, "6f1c2a8e", "6f1c", 1),
		"bad address":   strings.Replace(enc, "recipient=g1d4jhycmg", "recipient=g1d4jhycmh", 1),
		"bad token":     strings.Replace(enc, "token=ugnot", "token=uatom", 1),
		"fees too high": strings.Replace(enc, ":7500", ":997501", 1),
		"zero fee":      strings.Replace(enc, ":2500", ":0", 1),
		"min_out":       strings.Replace(enc, "min_out=1000000", "min_out=999999", 1),
		"needless swap": strings.Replace(enc, "route=", "route=ugnot:ugnot:3000", 1),
		"field order":   strings.Replace(enc, "id=6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b;token=ugnot", "token=ugnot;id=6f1c2a8e4b3d4f0a9e7c5b1d2f3a4e5b", 1),
		"extra field":   enc + ";memo=x",
	}

	for name, s := range cases {
		if _, err := Decode(s); err == nil {
			t.Errorf("%s: decoded", name)
		}
	}

	v := vector()
	for i := 0; i < MaxFees; i++ {
		v.Fees = append(v.Fees, Fee{v.Recipient, 1})
	}

	uassert.Error(t, v.Validate())
}

func TestRoutes(t *testing.T) {
	gns := "gno.land/r/gnoswap/gns.GNS"
	ok := []string{
		foo + ":" + testToken + ":3000",
		foo + ":" + gns + ":500*POOL*" + gns + ":" + testToken + ":10000",
	}

	for _, route := range ok {
		s := swapVector()
		s.Route = route
		uassert.NoError(t, s.Validate(), route)
	}

	bad := []string{
		"",
		foo + ":" + testToken + ":42",
		gns + ":" + testToken + ":3000",
		foo + ":" + gns + ":3000",
		foo + ":ugnot:3000*POOL*ugnot:" + testToken + ":3000",
		foo + ":" + testToken,
	}

	for _, route := range bad {
		s := swapVector()
		s.Route = route
		uassert.Error(t, s.Validate(), route)
	}

	// a realm can't wrap or unwrap GNOT
	s := swapVector()
	s.Token, s.Route = Native, "ugnot:"+testToken+":3000"
	uassert.Error(t, s.Validate())

	s = swapVector()
	s.Fees = []Fee{{s.Recipient, 990_001}}
	uassert.Error(t, s.Validate())
}

func TestIsToken(t *testing.T) {
	uassert.True(t, IsToken("ugnot"))
	uassert.True(t, IsToken("gno.land/r/gnoland/wugnot.wugnot"))
	uassert.False(t, IsToken("gno.land/r/gnoland/wugnot"))
	uassert.False(t, IsToken("gno.land/p/demo/foo.FOO"))
	uassert.False(t, IsToken("gno.land/r/demo/foo20.FOO;x"))
	uassert.False(t, IsToken("gno.land/r/demo/foo20.FOO*POOL*"))
	uassert.False(t, IsToken("gno.land/r/demo/foo20."))
}
