# Perspicio Core

Base de integração do Perspicio OS (Debian 13 Trixie, KDE Plasma, Wayland). Licença MIT, exceto o backport do KWin (GPL-2.0-or-later).

| Pacote | Função | Pasta |
|---|---|---|
| `perspicio-core` | Dependências essenciais, repositório APT oficial e prioridades | `core/` |
| `perspicio-defaults` | Aplicativos padrão, teclas de atalho e privacidade | `defaults/` |
| `perspicio-desktop` | Metapacote: Plasma, Perspicio UI e aplicativos nativos | `debian/control` |
| `perspicio-release` | Identificação e versão do sistema | `release/` |
| `perspicio-kwin-fix` | Backport do efeito de maximização (KDE 505478) | `kwin-fix/` |

Sem serviços residentes, sem telemetria, sem mudanças no kernel e sem remover nada do KDE.

## Compilar e instalar

    ./build-deb.sh
    cd .. && sudo apt install ./perspicio-{core,defaults,desktop,release,kwin-fix}_0.1.2_all.deb

Isso supõe o repositório do Perspicio OS já configurado. Em um Debian sem ele, instale antes o chaveiro,
o core e o release, e atualize as listas:

    sudo apt install ./perspicio-archive-keyring_0.1.0_all.deb ./perspicio-{core,release}_0.1.2_all.deb
    sudo apt update
    sudo apt install ./perspicio-{defaults,desktop,kwin-fix}_0.1.2_all.deb

Os padrões valem a partir do próximo login no Plasma.

## Como funciona

**Repositório.** O core cria `/etc/apt/sources.list.d/perspicio.sources` só se o endereço ainda não estiver em nenhuma
fonte, mesmo desativada. O repositório complementa o Debian: em nome repetido, vence o pacote do Debian, exceto nos
componentes nativos listados em `core/perspicio.pref`. **App nativo novo: acrescente o nome a essa lista.**

**Padrões.** Um script de ambiente do Plasma acrescenta pastas do pacote aos caminhos XDG. Quem decide, em ordem:
usuário, administrador (`/etc/xdg`), Perspicio OS, KDE. Nenhum arquivo do usuário é escrito.

| O quê | Onde editar |
|---|---|
| Tipos de arquivo | `defaults/share/applications/kde-mimeapps.list` |
| Teclas de atalho | `defaults/shortcuts/shortcuts.list` e `debian/perspicio-defaults.triggers` |
| Terminal, privacidade | `defaults/xdg/` |
| Rede | `defaults/NetworkManager/` |

**Identificação.** Instalar os pacotes não muda o `/etc/os-release`. Só em uma instalação dedicada:

    sudo perspicio-identity enable     # pede confirmação; um instalador usa --dedicated
    sudo perspicio-identity disable    # desfaz; remover o pacote também desfaz

**KWin.** O pacote `perspicio-kwin-fix` aplica o backport oficial do KDE 505478 somente ao script com o hash original conhecido. O dpkg mantém o arquivo original e atualizações futuras do Debian continuam livres; quando o script mudar, o desvio é removido. A correção não desativa animações. Veja `kwin-fix/ORIGEM.md` e execute `perspicio-kwin-fix status`.

## Testes

`tests/static.sh` roda em toda compilação. `tests/lifecycle.sh` instala, atualiza e remove os pacotes: **altera o
sistema**, então rode apenas em um contêiner ou chroot descartável.

O ciclo do backport é testado separadamente com `tests/kwin-lifecycle.sh KWINDATA.deb PERSPICIO_KWIN_FIX.deb`, em uma raiz dpkg temporária. O CI cria uma fixture do arquivo original por reversão do patch e executa os testes; o pacote real do Debian também pode ser utilizado.

## Publicar no repositório APT

Este projeto gera cinco pacotes com nomes diferentes do repositório, e o `scripts/sync-releases.sh` do `perspicio-apt`
interrompe a sincronização inteira nesse caso. Antes da primeira release, acrescente `perspicio-core` a
`conf/repositories.list` e estas linhas depois de `perspicio-ui:perspicio-ui-gallery) ;;`:

    perspicio-core:perspicio-core|perspicio-core:perspicio-defaults) ;;
    perspicio-core:perspicio-desktop|perspicio-core:perspicio-release|perspicio-core:perspicio-kwin-fix) ;;
