#!/bin/sh
# Conferências rápidas dos arquivos do projeto (rodam a cada compilação do pacote).
set -e
cd "$(dirname "$0")/.."
fail() { echo "FALHOU: $*" >&2; exit 1; }

for f in release/perspicio-identity defaults/env/*.sh defaults/shortcuts/update-shortcuts debian/*.postinst debian/*.postrm debian/*.prerm tests/*.sh build-deb.sh; do
    case "$(head -n 1 "$f")" in
        *bash*) bash -n "$f" ;;
        *) sh -n "$f" ;;
    esac || fail "sintaxe de $f"
done

mime=defaults/share/applications/kde-mimeapps.list
[ -z "$(grep -E '^[^#[].*=' "$mime" | cut -d= -f1 | sort | uniq -d)" ] || fail "tipo MIME repetido"
! grep -vE '^(#.*|\[Default Applications\]|[a-z]+/[a-zA-Z0-9.+-]+=[a-z]+\.desktop|)$' "$mime" || fail "linha inválida em $mime"
! grep -qE '^text/html=' "$mime" || fail "text/html é do navegador"

list=defaults/shortcuts/shortcuts.list
[ -z "$(grep -v '^#' $list | awk '{print $2}' | sort | uniq -d)" ] || fail "tecla repetida em $list"
for app in $(awk '!/^#/{print $1, $3}' $list); do
    grep -qx "interest-noawait /usr/share/applications/$app.desktop" debian/perspicio-defaults.triggers || fail "falta o gatilho de $app"
done

( . release/os-release; [ "$ID" = perspicio ] && [ "$ID_LIKE" = debian ] && [ "$VERSION_CODENAME" = trixie ] ) || fail "os-release"
grep -qx 'Suites: trixie' core/perspicio.sources || fail "fonte do APT"
echo "Conferências estáticas: OK"
