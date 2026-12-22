# Padrões do Perspicio OS para a sessão do Plasma (lido pelo startplasma no login).
#
# Só acrescenta pastas do pacote aos caminhos XDG; nenhum arquivo do usuário é tocado.
# Quem decide, em ordem: usuário > /etc/xdg > Perspicio OS > padrões do KDE.
# Para desligar tudo, apague este arquivo e entre de novo na sessão.

if [ -d /usr/share/perspicio-defaults/xdg ]; then
    XDG_CONFIG_DIRS="${XDG_CONFIG_DIRS:-/etc/xdg}"
    case ":$XDG_CONFIG_DIRS:" in
        *:/usr/share/perspicio-defaults/xdg:*) ;;
        *) XDG_CONFIG_DIRS="$XDG_CONFIG_DIRS:/usr/share/perspicio-defaults/xdg" ;;
    esac
    XDG_DATA_DIRS="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    case ":$XDG_DATA_DIRS:" in
        *:/usr/share/perspicio-defaults/share:*) ;;
        *) XDG_DATA_DIRS="/usr/share/perspicio-defaults/share:/var/lib/perspicio-defaults/share:$XDG_DATA_DIRS" ;;
    esac
    export XDG_CONFIG_DIRS XDG_DATA_DIRS
fi
