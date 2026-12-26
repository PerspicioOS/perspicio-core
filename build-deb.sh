#!/bin/sh
# Gera os pacotes .deb do Perspicio Core (rodar dentro da pasta do projeto, no Debian 13).
set -e
cd "$(dirname "$0")"

# Evita erro de "relógio" quando o zip veio de outro computador
find . -type f -not -path './.git/*' -exec touch {} +

dpkg -s build-essential debhelper dpkg-dev >/dev/null 2>&1 || sudo apt install -y build-essential debhelper dpkg-dev

dpkg-buildpackage -us -uc -b

VERSION=$(dpkg-parsechangelog -S Version)
echo
echo "Pronto! Os pacotes estão na pasta acima:"
ls -1 ../perspicio-core_"${VERSION}"_all.deb ../perspicio-defaults_"${VERSION}"_all.deb \
      ../perspicio-desktop_"${VERSION}"_all.deb ../perspicio-release_"${VERSION}"_all.deb \
      ../perspicio-kwin-fix_"${VERSION}"_all.deb
