#!/usr/bin/env bash
set -euo pipefail

version=2.16.0-rc4
destino="${1:-$PWD}"
origen=$(mktemp -d)
trap 'rm -rf -- "$origen"' EXIT
git clone --quiet --depth 1 --single-branch --branch "v$version" \
  https://github.com/rancher/rancher.git "$origen/rancher"
[[ "$(git -C "$origen/rancher" rev-parse --short=7 HEAD)" == d27a28d ]]

chart="$origen/rancher/chart"
# Sustituye los mismos marcadores que el empaquetador de Rancher.
sed -i -e "s/0\.0\.0-VERSION/$version/g" -e "s/%APP_VERSION%/v$version/g" "$chart/Chart.yaml"
helm package "$chart" --destination "$destino"
helm show chart "$destino/rancher-$version.tgz"
