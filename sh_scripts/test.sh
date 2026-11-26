#!/usr/bin/env bash
source "$(dirname "$0")/_lib.sh"

cd "$ROOT"

gno fmt -diff -q ./... >/dev/null || die "run gno fmt -w ./..."
gno lint ./...
gno test "$@" ./...
