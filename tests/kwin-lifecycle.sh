#!/bin/bash
# Teste isolado: nenhum arquivo do host nem sessão gráfica são alterados.
# Uso: tests/kwin-lifecycle.sh KWINDATA_ORIGINAL.deb PERSPICIO_KWIN_FIX.deb
set -euo pipefail
[ "$#" = 2 ] || { echo "Uso: $0 kwin-data.deb perspicio-kwin-fix.deb" >&2; exit 2; }
if [ "$(id -u)" != 0 ]; then
    exec unshare -Ur -- "$0" "$@"
fi
original=$(realpath -e "$1")
fix=$(realpath -e "$2")
[ "$(dpkg-deb -f "$original" Package)" = kwin-data ]
[ "$(dpkg-deb -f "$fix" Package)" = perspicio-kwin-fix ]
base=$(mktemp -d)
trap 'rm -rf -- "$base"' EXIT
root="$base/root"
mkdir -p "$root/var/lib/dpkg"/{updates,info,triggers} "$root/var/log"
touch "$root/var/lib/dpkg/status"
file=/usr/share/kwin/effects/maximize/contents/code/main.js
target=$root$file
saved=$target.perspicio-distrib
expected=735ce5659966d1f9689a0b62b546dd17f7ebaf1db4d52c6285d889da9194f5d1
patched=93b58a1b99e2cd50800db35a4243af4858c3c89f8a7e7e2178c97e3eb6fe55be
dp() { dpkg --root "$root" --force-script-chrootless "$@"; }
sha() { sha256sum -- "$1" | cut -d ' ' -f1; }
own() { dpkg-divert --root "$root" --listpackage "$file"; }
ok() { printf 'OK: %s\n' "$*"; }
active() { [ "$(own)" = perspicio-kwin-fix ] && [ "$(sha "$target")" = "$patched" ] && [ "$(sha "$saved")" = "$expected" ]; }
clean() { [ -z "$(own)" ] && [ ! -e "$saved" ]; }

dp -i "$original"
[ "$(sha "$target")" = "$expected" ]
dp -i "$fix"
active
ok 'instalação limpa sobre kwin-data original reconhecido'
dp -i "$fix"
active
ok 'reinstalação idempotente'
dp -i "$original"
active
ok 'reinstalação Debian conserva a correção e original'
dp --remove perspicio-kwin-fix
clean
[ "$(sha "$target")" = "$expected" ]
ok 'remoção devolve exatamente o arquivo Debian'

# Reproduz a alteração manual aplicada e a cópia de segurança anterior.
cp "$target" "$target.perspicio-backup"
sed '/Make sure all animations end on the same frame/d' "$(dirname "$0")/../kwin-fix/main.js" > "$target"
dp -i "$fix"
active
[ "$(sha "$target.perspicio-backup")" = "$expected" ]
ok 'migração do teste manual preserva backup e adota o original'
dp --remove perspicio-kwin-fix
clean
[ "$(sha "$target")" = "$expected" ]
rm "$target.perspicio-backup"

# Arquivo alterado fora do pacote: não o substituir.
printf '// personalizacao local\n' >> "$target"
local_hash=$(sha "$target")
dp -i "$fix"
clean
[ "$(sha "$target")" = "$local_hash" ]
ok 'arquivo desconhecido preservado'
dp --remove perspicio-kwin-fix
dp -i "$original"
# Não adotar automaticamente desvio criado por outro administrador/pacote.
dpkg-divert --root "$root" --local --rename --add "$file"
dp -i "$fix"
[ "$(own)" = LOCAL ]
[ -f "$target.distrib" ]
[ ! -e "$target" ]
dp --remove perspicio-kwin-fix
dpkg-divert --root "$root" --local --rename --remove "$file"
ok 'desvio de terceiros respeitado'
# Correção manual sem backup: nunca inventar ou substituir o original.
sed '/Make sure all animations end on the same frame/d' "$(dirname "$0")/../kwin-fix/main.js" > "$target"
manual_hash=$(sha "$target")
dp -i "$fix"
clean
[ "$(sha "$target")" = "$manual_hash" ]
ok 'correção manual sem backup é preservada'
dp --remove perspicio-kwin-fix
dp -i "$original"
dp -i "$fix"
active

# Simula uma atualização futura do Debian com novo conteúdo.
build_future() {
    dir=$base/future
    rm -rf "$dir"
    mkdir -p "$dir/DEBIAN"
    cat > "$dir/DEBIAN/control" <<CONTROL
Package: kwin-data
Version: $1
Architecture: all
Maintainer: Test <test@example.invalid>
Description: fixture de atualizacao (nao distribuir)
CONTROL
    if [ "$2" = changed ]; then
        mkdir -p "$dir$(dirname "$file")"
        printf '// fixture futura do Debian\n' > "$dir$file"
    fi
    dpkg-deb --root-owner-group -b "$dir" "$base/future.deb" >/dev/null
}
build_future '4:6.3.6-1+deb13u2' changed
dp -i "$base/future.deb"
clean
grep -Fxq '// fixture futura do Debian' "$target"
[ "$(dp --audit)" = "" ]
ok 'gatilho entrega atualização Debian diferente sem bloquear o APT'

# Volta ao script original, automaticamente ganha o backport de novo.
dp --force-downgrade -i "$original"
active
ok 'downgrade/reinstalação do Debian reaplica somente ao hash conhecido'

# Uma alteração local sobre a correção deve ser preservada ao remover.
printf '// local sobre backport\n' >> "$target"
custom_hash=$(sha "$target")
dp --remove perspicio-kwin-fix
clean
[ "$(sha "$target")" = "$expected" ]
cached=$(find "$(dirname "$target")" -name 'main.js.perspicio-local.*' -print -quit)
[ -n "$cached" ] && [ "$(sha "$cached")" = "$custom_hash" ]
ok 'remoção restaura o Debian e conserva ajuste local'

dp -i "$fix"
active
build_future '4:6.3.6-1+deb13u3' removed
dp -i "$base/future.deb"
clean
[ ! -e "$target" ]
ok 'versão futura sem script não deixa implementação antiga'

dp --purge perspicio-kwin-fix
[ -z "$(own)" ]
[ "$(dp --audit)" = "" ]
ok 'purga e auditoria dpkg limpas'
