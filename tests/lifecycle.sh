#!/bin/bash
# Instalação, atualização e remoção dos pacotes. ALTERA O SISTEMA: rode como root e só em um
# contêiner ou chroot descartável, com o APT funcionando.
#   PERSPICIO_DESCARTAVEL=1 tests/lifecycle.sh PASTA_DOS_DEBS PASTA_DOS_DEBS_NOVOS CHAVEIRO.deb
set -u
[ "${PERSPICIO_DESCARTAVEL-}" = 1 ] && [ "$(id -u)" = 0 ] && [ $# = 3 ] || { sed -n 2,4p "$0"; exit 2; }
OLD=$(realpath "$1") NEW=$(realpath "$2") KEY=$(realpath "$3")
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
SRC=/etc/apt/sources.list.d/perspicio.sources
n=0 bad=0
ok() { n=$((n+1)); local d=$1; shift; if "$@" >/tmp/lc.out 2>&1; then echo "ok   $d"; else bad=$((bad+1)); echo "FALHOU $d"; sed 's/^/       /' /tmp/lc.out | tail -5; fi; }
no() { ! "$@"; }
# confold: como responder "manter a minha versão" quando o administrador alterou um arquivo
inst() { apt-get install -y --allow-downgrades -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@" </dev/null; }
is_debian() { [ "$(readlink /etc/os-release)" = ../usr/lib/os-release ] && [ -z "$(dpkg-divert --listpackage /etc/os-release)" ] && [ ! -e /etc/os-release.debian ]; }
id_is() { ( . /etc/os-release; [ "$ID" = "$1" ] ); }
native() { apt-cache policy fine | grep -q 'Candidate: [0-9]'; }
pkgs() { dpkg-query -W -f '${db:Status-Abbrev} ${Package}\n' | awk '$1=="ii"{print $2}' | grep -v -e '^perspicio-' -e '^qml6-module-perspicio'; }
base=$(. /etc/os-release; echo "$ID")
# Tudo o que já existia em /etc e nos padrões do KDE não pode mudar
snap() { find /etc /usr/share/applications /usr/share/kglobalaccel /boot -type f -not -path '/etc/apt/sources.list.d/perspicio*' -not -path '/etc/apt/preferences.d/perspicio.pref' -not -path '/etc/xdg/plasma-workspace/env/perspicio-defaults.sh' -not -name '*cache*' -print0 | sort -z | xargs -0 sha256sum; }

snap > /tmp/snap0; pkgs > /tmp/pkgs0
echo "== Instalação"
ok "instala core, release e defaults"        inst "$KEY" "$OLD"/perspicio-{core,release,defaults}_*.deb
ok "fonte do APT criada igual ao modelo"     cmp /usr/share/perspicio-core/perspicio.sources $SRC
ok "apt update com assinatura válida"        bash -c 'o=$(apt-get update 2>&1); echo "$o"; ! grep -qE "^(E|W|Err)" <<<"$o"'
ok "aplicativos nativos disponíveis"         native
ok "identificação continua a do Debian"      is_debian
ok "nenhum arquivo existente alterado"       bash -c "$(declare -f snap); snap | diff /tmp/snap0 -"
ok "nenhum pacote removido"                  bash -c "$(declare -f pkgs); pkgs | comm -13 - <(sort /tmp/pkgs0) | (! grep .)" 
ok "dpkg --audit limpo"                      bash -c '[ -z "$(dpkg --audit)" ]'

echo "== Identificação"
ok "sem terminal e sem --dedicated, recusa"  no perspicio-identity enable </dev/null
ok "recusa não deixa rastro"                 is_debian
ok "enable --dedicated"                      perspicio-identity enable --dedicated
ok "sistema é o Perspicio OS"                id_is perspicio
ok "repetir enable não muda nada"            perspicio-identity enable --dedicated
ok "reinstalar base-files preserva"          apt-get install -y --reinstall base-files
ok "ainda é o Perspicio OS"                  id_is perspicio

echo "== Atualização"
echo '# ajuste local' >> /etc/apt/preferences.d/perspicio.pref
sed -i 's/^Types: deb$/Types: deb\nEnabled: no/' $SRC; sha256sum $SRC > /tmp/src.sum
ok "atualiza os pacotes"                     inst "$NEW"/perspicio-{core,release,defaults}_*.deb
ok "versão nova instalada"                   bash -c 'dpkg-query -W -f "\${Version}" perspicio-core | grep -vqx 0.1.0'
ok "ajuste do administrador mantido"         grep -q 'ajuste local' /etc/apt/preferences.d/perspicio.pref
ok "fonte desativada continua desativada"    sha256sum -c /tmp/src.sum
ok "identificação mantida"                   id_is perspicio
rm $SRC
ok "volta à versão anterior"                 inst "$OLD"/perspicio-{core,release,defaults}_*.deb
ok "fonte apagada não é recriada"            no test -e $SRC

echo "== Remoção"
ok "remove release (e o que depende dele)"   apt-get remove -y perspicio-release
ok "identificação do Debian restaurada"      is_debian
ok "ID original"                             id_is "$base"
ok "purga core e defaults"                   apt-get purge -y perspicio-core perspicio-defaults perspicio-release
ok "sem restos"                              bash -c '! ls -d /etc/apt/*/perspicio* /var/lib/perspicio* /usr/share/perspicio* /usr/lib/perspicio* /etc/xdg/plasma-workspace/env/perspicio* 2>/dev/null'
ok "sistema igual ao inicial"                bash -c "$(declare -f snap); snap | diff /tmp/snap0 -"

echo "== Fonte: remover, reinstalar e conviver com outra"
ok "reinstala do zero"                       inst "$OLD"/perspicio-{core,release}_*.deb
ok "fonte criada"                            test -f $SRC
ok "remove (sem purgar)"                     apt-get remove -y perspicio-core
ok "fonte desativada, não apagada"           bash -c "[ ! -e $SRC ] && [ -f $SRC.disabled ]"
ok "apt update sem erros após remover"       bash -c 'o=$(apt-get update 2>&1); echo "$o"; ! grep -qE "^(E|Err)" <<<"$o"'
ok "reinstalar reativa a fonte"              bash -c "apt-get install -y $OLD/perspicio-core_*.deb && [ -f $SRC ]"
ok "purga"                                   apt-get purge -y perspicio-core
ok "purga apaga a fonte"                     bash -c "! ls $SRC* 2>/dev/null"
echo 'deb [signed-by=/usr/share/keyrings/perspicio-archive-keyring.gpg] https://perspicioos.github.io/perspicio-apt trixie main' > /etc/apt/sources.list.d/meu-perspicio.list
ok "instala com o repositório já configurado" inst "$OLD"/perspicio-core_*.deb
ok "não duplica a fonte"                     no test -e $SRC
ok "apt update sem conflito"                 bash -c 'o=$(apt-get update 2>&1); echo "$o"; ! grep -qE "^(E|W|Err)" <<<"$o"'
ok "purga mantém a fonte do administrador"   bash -c 'apt-get purge -y perspicio-core && test -f /etc/apt/sources.list.d/meu-perspicio.list'
rm /etc/apt/sources.list.d/meu-perspicio.list

echo; echo "$((n-bad)) de $n conferências passaram"; [ $bad = 0 ]
