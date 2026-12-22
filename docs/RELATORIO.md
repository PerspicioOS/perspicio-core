# Relatório do Perspicio Core 0.1.0

21/12/2026

## Ambiente de teste

O ambiente usado não tem acesso aos espelhos do Debian. Os testes rodaram em chroots descartáveis do Ubuntu 25.04, com
versões próximas às do Debian 13: Plasma 6.3.4 (Debian: 6.3.6), Qt 6.8.3 (Debian: 6.8.2), APT 3.0. O repositório testado
é o oficial, com os pacotes e a assinatura originais, servido localmente no mesmo endereço.

## Resultados

| Teste | Resultado |
|---|---|
| Instalação, atualização, retorno de versão, remoção e purga (`tests/lifecycle.sh`) | 40 de 40 |
| Arquivos já existentes em `/etc`, `/boot` e nos padrões do KDE, antes e depois | idênticos |
| `perspicio-desktop` com os 12 aplicativos reais do repositório assinado | instala; nenhum pacote removido |
| Remover o PCalc | sai só o PCalc; `autoremove` não propõe nada |
| Tipos de arquivo consultados por KService, GIO e xdg-mime | nativos, em usuário novo |
| Teclas no KWin (Wayland): Print, Meta+E, Ctrl+Alt+T, Meta+Esc, Calculadora, Configurações | nativos, sem gravar nada no perfil |
| Remover o Pulse, ou o `perspicio-defaults` | teclas e tipos voltam aos aplicativos do KDE |
| Usuário com escolhas próprias (PDF, imagem, terminal, teclas, área de transferência) | escolhas mantidas |
| Escolha do administrador em `/etc/xdg/mimeapps.list` | mantida |
| Identificação: ativar, reinstalar o `base-files`, atualizar, remover | correta em todas as etapas |
| lintian (perfil Debian) | sem erros; uma exceção documentada (prioridades do APT) |

## Corrigido durante os testes

Na primeira versão dos atalhos, o KWin gravava `none` no perfil do usuário para os aplicativos do KDE que disputavam a
mesma tecla, e isso permanecia depois de remover o pacote. Agora não há disputa e nada é gravado.

## Decisões

- **Aplicativos nativos como `Recommends`.** Cada um pode ser desinstalado sem levar o metapacote junto. Em uma
  instalação com `--no-install-recommends` (comum em ISO), é preciso listá-los.
- **Fora dos padrões:** HTML (navegador), CSV e TSV (planilha) e arquivos `.desktop`.
- **Privacidade:** histórico da área de transferência não é gravado entre sessões; a busca indexa só nomes de arquivos;
  relatórios de uso e de falhas ficam desligados; IPv6 com endereços temporários.
- **`x-terminal-emulator`** não muda: é uma alternativa do sistema registrada pelo próprio Vox. No Plasma, o Vox já é o
  terminal padrão.

## Não testado

- Debian 13 real, login completo pelo SDDM e o Dell Latitude 3400. A sessão foi montada com o script de ambiente do
  próprio Plasma e um KWin virtual.
- Pressionar as teclas em um teclado físico: foi conferido o registro delas no KWin.
- Efeito do IPv6 temporário em uma rede real: foi conferida a leitura da configuração pelo NetworkManager.

## Para a etapa do instalador

O GRUB do Debian costuma derivar seu nome da identificação do sistema. Com ela ativa, confira o carregamento com Secure
Boot, porque o GRUB assinado do Debian espera a pasta `EFI/debian`.
