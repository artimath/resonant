#!/bin/bash
set -eu
for bin in /opt/homebrew/opt/swift/*.xctoolchain/usr/bin; do
    if [[ -x "$bin/wasm-ld" && -x "$bin/clang" ]]; then
        export BLOOD_CC="${BLOOD_CC:-$bin/clang}"
        export BLOOD_WASM_LD="${BLOOD_WASM_LD:-$bin/wasm-ld}"
        break
    fi
done
blood --db .build/web-db build resonant --target wasm32-unknown-unknown --emit cdylib -o .build/site/resonant.wasm
