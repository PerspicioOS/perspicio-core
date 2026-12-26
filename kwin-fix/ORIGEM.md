# Correção KDE 505478

Código original: KWin v6.3.6, obtido do pacote Debian trixie
`kwin-data 4:6.3.6-1+deb13u1` (SHA-256 do DEB:
`0b4c48298be4100e855a49e0974c954851b96b85c37b5b1ea9f172ebfb1beff5`).
`main.js` inclui a correção oficial de Marcin Woźniak:
https://invent.kde.org/plasma/kwin/-/commit/98bd108f093fce3677a8fd4fbf8521c4fc9e9d5d
e está sob GPL-2.0-or-later (veja o cabeçalho original).
A alteração está isolada em `505478.patch`.

O pacote só desvia um script exatamente reconhecido pelo SHA-256. Se o Debian
mudar o conteúdo ou remover o arquivo, o gatilho do dpkg restaura a versão do
Debian e remove o desvio. O mesmo ocorre ao remover o pacote. Não há processo
residente, configuração de usuário ou troca de binário do KWin.
Reinicie a sessão para o KWin reler o efeito. Use `perspicio-kwin-fix status`.
