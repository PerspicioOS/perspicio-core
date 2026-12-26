#!/bin/sh
# Gera só uma fixture mínima, fora da pasta dos artefatos publicáveis.
# Para testes reais, use o kwin-data do repositório autenticado do Debian.
set -eu
[ "$#" = 1 ] || { echo "Uso: $0 /caminho/fixture.deb" >&2; exit 2; }
out=$(realpath -m "$1")
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
file=usr/share/kwin/effects/maximize/contents/code/main.js
mkdir -p "$tmp/DEBIAN" "$tmp/$(dirname "$file")"
patch --batch --reverse --output="$tmp/$file" "$here/kwin-fix/main.js" "$here/kwin-fix/505478.patch"
printf '%s  %s\n' 735ce5659966d1f9689a0b62b546dd17f7ebaf1db4d52c6285d889da9194f5d1 "$tmp/$file" | sha256sum -c -
cat > "$tmp/DEBIAN/control" <<'CONTROL'
Package: kwin-data
Version: 4:6.3.6-1+deb13u1
Architecture: all
Maintainer: Test <test@example.invalid>
Description: fixture de teste (nao distribuir)
CONTROL
dpkg-deb --root-owner-group -b "$tmp" "$out"
