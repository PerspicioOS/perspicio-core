#!/bin/bash
# Instalação, atualização e remoção dos pacotes. ALTERA O SISTEMA: rode como root e só em um
# ambiente virtualizado descartável, com o APT funcionando.
#   PERSPICIO_DESCARTAVEL=1 tests/lifecycle.sh PASTA_DOS_DEBS PASTA_DOS_DEBS_NOVOS CHAVEIRO.deb
set -uo pipefail
[ "${PERSPICIO_DESCARTAVEL-}" = 1 ] && [ "$(id -u)" = 0 ] && [ $# = 3 ] || { sed -n 2,4p "$0"; exit 2; }
if ! systemd-detect-virt --quiet; then
    echo "FALHOU: ambiente virtualizado obrigatório." >&2
    exit 2
fi

if [ ! -f /etc/perspicio-auditoria-descartavel ]; then
    echo "FALHOU: marcador de ambiente descartável ausente." >&2
    exit 2
fi

OLD=$(realpath -e "$1") || exit 2
NEW=$(realpath -e "$2") || exit 2
KEY=$(realpath -e "$3") || exit 2

if [ ! -d "$OLD" ] || [ ! -d "$NEW" ] || [ ! -f "$KEY" ]; then
    echo "FALHOU: caminhos inválidos." >&2
    exit 2
fi

WORK=$(umask 077; mktemp -d /tmp/perspicio-lifecycle.XXXXXXXX) || exit 2
export WORK
echo "Registros do teste: $WORK"
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
SRC=/etc/apt/sources.list.d/perspicio.sources
n=0 bad=0
ok() {
    n=$((n+1))
    local d=$1 log="$WORK/test-$n.log"
    shift
    if "$@" >"$log" 2>&1; then
        echo "ok   $d"
    else
        bad=$((bad+1))
        echo "FALHOU $d"
        sed 's/^/       /' "$log" | tail -10
        echo "Teste interrompido na conferência $n."
        echo "Registros preservados em: $WORK"
        exit 1
    fi
}
no() { ! "$@"; }
check_versions() {
    local dir=$1 pkg expected installed
    local -a files

    for pkg in perspicio-core perspicio-release perspicio-defaults; do
        files=("$dir"/"$pkg"_*.deb)

        if [ "${#files[@]}" -ne 1 ] || [ ! -f "${files[0]}" ]; then
            echo "Pacote ausente ou ambiguo: $pkg"
            return 1
        fi

        expected=$(dpkg-deb -f "${files[0]}" Version) || return 1
        installed=$(dpkg-query -W -f '${Version} ${Status}' "$pkg") || return 1

        printf '%s: esperada=%s instalada=%s\n'             "$pkg" "$expected" "$installed"

        [ "$expected install ok installed" = "$installed" ] || return 1
    done
}
# confold: como responder "manter a minha versão" quando o administrador alterou um arquivo
inst() { apt-get install -y --allow-downgrades -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@" </dev/null; }
is_debian() { [ "$(readlink /etc/os-release)" = ../usr/lib/os-release ] && [ -z "$(dpkg-divert --listpackage /etc/os-release)" ] && [ ! -e /etc/os-release.debian ]; }
id_is() { ( . /etc/os-release; [ "$ID" = "$1" ] ); }
native() {
    local policy
    policy=$(LC_ALL=C apt-cache policy fine) || return 1
    printf '%s\n' "$policy"
    grep -Eq 'Candidate: [0-9]' <<<"$policy" &&
        grep -Fq 'https://perspicioos.github.io/perspicio-apt' <<<"$policy"
}
pkgs() { dpkg-query -W -f '${db:Status-Abbrev} ${binary:Package}\n' | awk '$1=="ii"{print $2}' | grep -v -e '^perspicio-' -e '^qml6-module-perspicio'; }
export -f pkgs
base=$(. /etc/os-release; echo "$ID")
# Tudo o que já existia em /etc e nos padrões do KDE não pode mudar
snap() { find /etc /usr/share/applications /usr/share/kglobalaccel /boot -type f -not -path '/etc/apt/sources.list.d/perspicio*' -not -path '/etc/apt/preferences.d/perspicio.pref' -not -path '/etc/xdg/plasma-workspace/env/perspicio-defaults.sh' -not -name '*cache*' -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum; }

for pkg in perspicio-core perspicio-release perspicio-defaults perspicio-desktop; do
    for dir in "$OLD" "$NEW"; do
        files=("$dir"/"$pkg"_*.deb)
        if [ "${#files[@]}" -ne 1 ] || [ ! -f "${files[0]}" ]; then
            echo "Pacote ausente ou ambiguo: $dir/$pkg"
            exit 2
        fi
        [ "$(dpkg-deb -f "${files[0]}" Package)" = "$pkg" ] || exit 2
    done

    old_version=$(dpkg-deb -f "$OLD"/"$pkg"_*.deb Version) || exit 2
    new_version=$(dpkg-deb -f "$NEW"/"$pkg"_*.deb Version) || exit 2

    dpkg --compare-versions "$new_version" gt "$old_version" || {
        echo "Versao nova invalida: $pkg"
        exit 2
    }
done

[ "$(dpkg-deb -f "$KEY" Package)" = perspicio-archive-keyring ] || exit 2

snap > "$WORK/snap0" || exit 2
pkgs > "$WORK/pkgs0" || exit 2
export -f snap
echo "== Instalação"
ok "instala core, release e defaults"        inst "$KEY" "$OLD"/perspicio-{core,release,defaults}_*.deb
ok "versões antigas instaladas" check_versions "$OLD"
ok "fonte do APT criada igual ao modelo"     cmp /usr/share/perspicio-core/perspicio.sources $SRC
ok "apt update com assinatura válida"        bash -c 'o=$(apt-get -o APT::Update::Error-Mode=any update 2>&1); rc=$?; echo "$o"; [ "$rc" -eq 0 ] && ! grep -qE "^(E|W|Err)" <<<"$o"'
ok "aplicativos nativos disponíveis"         native
ok "identificação continua a do Debian"      is_debian
ok "nenhum arquivo existente alterado" sha256sum --quiet -c "$WORK/snap0"
ok "nenhum pacote removido" bash -c '
    set -euo pipefail
    pkgs | LC_ALL=C sort -u > "$WORK/pkgs1"
    LC_ALL=C sort -u "$WORK/pkgs0" > "$WORK/pkgs0.sorted"
    LC_ALL=C comm -23 "$WORK/pkgs0.sorted" "$WORK/pkgs1" > "$WORK/pkgs-removidos"
    cat "$WORK/pkgs-removidos"
    test ! -s "$WORK/pkgs-removidos"
'
ok "dpkg --audit limpo"                      bash -c 'o=$(dpkg --audit) || exit 1; printf "%s\n" "$o"; [ -z "$o" ]'

echo "== Identificação"
ok "sem terminal e sem --dedicated, recusa"  no perspicio-identity enable </dev/null
ok "recusa não deixa rastro"                 is_debian
ok "enable --dedicated"                      perspicio-identity enable --dedicated
ok "sistema é o Perspicio OS"                id_is perspicio
ok "repetir enable não muda nada"            perspicio-identity enable --dedicated
ok "reinstalar base-files preserva"          apt-get install -y --reinstall base-files
ok "ainda é o Perspicio OS"                  id_is perspicio

echo "== Atualização"
echo '# ajuste local' >> /etc/apt/preferences.d/perspicio.pref || exit 1
sed -i 's/^Types: deb$/Types: deb\nEnabled: no/' "$SRC" || exit 1
sha256sum "$SRC" > "$WORK/src.sum" || exit 1
ok "atualiza os pacotes"                     inst "$NEW"/perspicio-{core,release,defaults}_*.deb
ok "versões novas instaladas" check_versions "$NEW"
ok "ajuste do administrador mantido"         grep -q 'ajuste local' /etc/apt/preferences.d/perspicio.pref
ok "fonte desativada continua desativada"    sha256sum -c "$WORK/src.sum"
ok "identificação mantida"                   id_is perspicio
rm "$SRC" || exit 1
ok "volta à versão anterior"                 inst "$OLD"/perspicio-{core,release,defaults}_*.deb
ok "versões antigas instaladas" check_versions "$OLD"
ok "fonte apagada não é recriada"            no test -e $SRC

echo "== Remoção"
ok "remove release (e o que depende dele)"   apt-get remove -y perspicio-release
ok "identificação do Debian restaurada"      is_debian
ok "ID original"                             id_is "$base"
ok "purga core e defaults"                   apt-get purge -y perspicio-core perspicio-defaults perspicio-release
ok "sem restos"                              bash -c '! ls -d /etc/apt/*/perspicio* /var/lib/perspicio* /usr/share/perspicio* /usr/lib/perspicio* /etc/xdg/plasma-workspace/env/perspicio* 2>/dev/null'
ok "sistema igual ao inicial" bash -c '
    set -euo pipefail
    snap > "$WORK/snap-final"
    diff -u "$WORK/snap0" "$WORK/snap-final"
'

echo "== Fonte: remover, reinstalar e conviver com outra"
ok "reinstala do zero"                       inst "$OLD"/perspicio-{core,release}_*.deb
ok "fonte criada"                            test -f $SRC
ok "remove (sem purgar)"                     apt-get remove -y perspicio-core
ok "fonte desativada, não apagada"           bash -c "[ ! -e $SRC ] && [ -f $SRC.disabled ]"
ok "apt update sem erros após remover"       bash -c 'o=$(apt-get -o APT::Update::Error-Mode=any update 2>&1); rc=$?; echo "$o"; [ "$rc" -eq 0 ] && ! grep -qE "^(E|Err)" <<<"$o"'
ok "reinstalar reativa a fonte"              bash -c "apt-get install -y $OLD/perspicio-core_*.deb && [ -f $SRC ]"
ok "purga"                                   apt-get purge -y perspicio-core
ok "purga apaga a fonte"                     bash -c "! ls $SRC* 2>/dev/null"
echo 'deb [signed-by=/usr/share/keyrings/perspicio-archive-keyring.gpg] https://perspicioos.github.io/perspicio-apt trixie main' > /etc/apt/sources.list.d/meu-perspicio.list
ok "instala com o repositório já configurado" inst "$OLD"/perspicio-core_*.deb
ok "não duplica a fonte"                     no test -e $SRC
ok "apt update sem conflito"                 bash -c 'o=$(apt-get -o APT::Update::Error-Mode=any update 2>&1); rc=$?; echo "$o"; [ "$rc" -eq 0 ] && ! grep -qE "^(E|W|Err)" <<<"$o"'
ok "purga mantém a fonte do administrador"   bash -c 'apt-get purge -y perspicio-core && test -f /etc/apt/sources.list.d/meu-perspicio.list'
rm /etc/apt/sources.list.d/meu-perspicio.list

echo; echo "$((n-bad)) de $n conferências passaram"; [ $bad = 0 ]
