#!/usr/bin/env bash
# Build the public Linux/amd64 Core and Agent after building the frontend.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"

test -s core/cmd/server/web/index.html
test -s core/cmd/server/web/kernark-license.txt

helper=agent/utils/vm/helper/bin/1panel-kvm-amd64
checksum=506a0724b65b50632198b2e2bf53d4063b8bbc0bfef15c1c2fca0536939b54b6
if [[ ! -s $helper ]]; then
    mkdir -p "$(dirname -- "$helper")"
    download=$(mktemp "${helper}.XXXXXX")
    trap 'rm -f -- "$download"' EXIT
    curl -fsSL --retry 3 --max-time 180 \
        https://resource.fit2cloud.com/1panel/resource/kvm/1panel-kvm-amd64 -o "$download"
    printf '%s  %s\n' "$checksum" "$download" | sha256sum -c -
    mv -- "$download" "$helper"
fi
printf '%s  %s\n' "$checksum" "$helper" | sha256sum -c -

mkdir -p build
for component in core agent; do
    (
        cd "$component"
        CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags '-s -w' \
            -o "../build/1panel-$component" ./cmd/server
    )
done
