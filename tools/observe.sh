#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc Observe.swift -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist \
    -Xlinker Info.plist -o "$work/observe"
"$work/observe" "$@"
