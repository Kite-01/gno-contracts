package router

import (
	"strconv"
	"strings"
	"time"

	"gno.land/r/nt/grc20reg/v0"
)

var rateNum, rateDen int64 = 1, 1

func SetRate(cur realm, num, den int64) {
	rateNum, rateDen = num, den
}

func ExactInSwapRoute(cur realm, inputToken string, outputToken string, amountIn string, routeArr string, quoteArr string, amountOutMin string, deadline int64, referrer string) (string, string) {
	if !strings.HasPrefix(routeArr, inputToken+":") || !strings.Contains(routeArr, ":"+outputToken+":") {
		panic("invalid route")
	}

	if time.Now().Unix() > deadline {
		panic("expired")
	}

	caller := cur.Previous().Address()
	in, _ := strconv.ParseInt(amountIn, 10, 64)
	min, _ := strconv.ParseInt(amountOutMin, 10, 64)
	out := in * rateNum / rateDen
	if out < min {
		panic("ExactIn: too few received")
	}

	grc20reg.TransferFrom(0, cur, inputToken, caller, cur.Address(), in)
	grc20reg.Transfer(0, cur, outputToken, caller, out)
	return amountIn, strconv.FormatInt(out, 10)
}
