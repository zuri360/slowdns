#!/usr/bin/env bash
# ============================================================================
#  ARKEY SlowDNS - mini instalador (sin clave de terceros)
#  Usa el binario propio slowdns + su install.sh oficial.
#  Flujo tipo "charly-tricks": dominio A + dominio NS + puerto SSH.
#  Uso:  bash arkey-slowdns.sh            (instalar/configurar)
#        bash arkey-slowdns.sh uninstall  (quitar el servicio)
# ============================================================================
set -euo pipefail

DIR=/root/slowdns
TARBALL_NAMES=(slowdns-linux-amd64.tar.gz slowdns-linux-arm64.tar.gz slowdns-linux-*.tar.gz)
C='\033[1;36m'; G='\033[1;32m'; Y='\033[1;33m'; R='\033[1;31m'; Z='\033[0m'

[[ $(id -u) == 0 ]] || { echo -e "${R}Corré como root.${Z}"; exit 1; }

line(){ echo -e "${C}------------------------------------------------------------${Z}"; }

# Libera el UDP :53 (apaga systemd-resolved u otro DNS que lo ocupe)
free_port_53(){
    local occ
    occ="$(ss -H -uln 'sport = :53' 2>/dev/null || true)"
    [[ -z "$occ" ]] && { echo -e "${G}Puerto 53 libre.${Z}"; return 0; }
    echo -e "${Y}Puerto 53 (UDP) ocupado — liberándolo...${Z}"
    ss -ulnp 'sport = :53' 2>/dev/null | sed 's/^/   /' || true
    # systemd-resolved (lo mas comun en Ubuntu/Debian)
    if systemctl list-unit-files 2>/dev/null | grep -q '^systemd-resolved'; then
        systemctl disable --now systemd-resolved 2>/dev/null || true
    fi
    # otros resolvers que puedan tomar el 53
    for svc in dnsmasq named bind9 unbound pdns-recursor coredns; do
        systemctl is-active --quiet "$svc" 2>/dev/null && { echo "   parando $svc"; systemctl disable --now "$svc" 2>/dev/null || true; }
    done
    # resolv.conf estatico (el symlink al stub de resolved queda muerto si no)
    if [[ -L /etc/resolv.conf ]] || ! grep -qs '^nameserver' /etc/resolv.conf; then
        rm -f /etc/resolv.conf
        printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf
    fi
    sleep 1
    if [[ -n "$(ss -H -uln 'sport = :53' 2>/dev/null || true)" ]]; then
        echo -e "${R}   Todavía hay algo en :53 (revisalo a mano):${Z}"
        ss -ulnp 'sport = :53' 2>/dev/null | sed 's/^/   /' || true
    else
        echo -e "${G}   Puerto 53 liberado.${Z}"
    fi
}

# --- ubicar/extraer/descargar binario + install.sh en $DIR -----------------
REPO_RAW="${SLOWDNS_REPO_RAW:-https://raw.githubusercontent.com/zuri360/slowdns/main}"
mkdir -p "$DIR"

# --- copia de seguridad de claves previas ANTES de tocar nada en $DIR -------
#   (por si algo de abajo las pisa; si elegís restaurar se usan estas copias)
KEYS_BAK=""
if [[ -s "$DIR/server.key" && -s "$DIR/server.pub" ]]; then
    KEYS_BAK="$(mktemp -d /root/.slowdns-keys.XXXXXX)"
    cp -p "$DIR/server.key" "$DIR/server.pub" "$KEYS_BAK/"
    trap 'rm -rf "$KEYS_BAK"' EXIT
fi

# 1) tar.gz local (si lo subiste a mano)
if [[ ! -f "$DIR/slowdns" || ! -f "$DIR/install.sh" ]]; then
    here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo /root)"
    found=""
    for d in "$here" "$PWD" /root; do
        for pat in "${TARBALL_NAMES[@]}"; do
            for f in "$d"/$pat; do [[ -f "$f" ]] && { found="$f"; break 3; }; done
        done
    done
    [[ -n "$found" ]] && { echo -e "${C}Extrayendo ${found##*/} ...${Z}"; tar -xzf "$found" -C "$DIR"; }
fi

# 2) si todavia faltan, bajarlos del repo (modo one-liner por curl)
dl(){ curl -fsSL "$1" -o "$2" 2>/dev/null || wget -qO "$2" "$1" 2>/dev/null; }
if [[ ! -f "$DIR/install.sh" ]]; then
    echo -e "${C}Descargando install.sh del repo...${Z}"; dl "$REPO_RAW/install.sh" "$DIR/install.sh" || true
fi
if [[ ! -f "$DIR/slowdns" ]]; then
    case "$(uname -m)" in
        x86_64|amd64) BIN=slowdns ;;
        aarch64|arm64) BIN=slowdns-arm64 ;;
        armv7l|armv7|arm) BIN=slowdns-arm ;;
        i?86) BIN=slowdns-386 ;;
        *) BIN=slowdns ;;
    esac
    echo -e "${C}Descargando binario slowdns ($BIN)...${Z}"; dl "$REPO_RAW/$BIN" "$DIR/slowdns" || true
fi

[[ -s "$DIR/slowdns" && -s "$DIR/install.sh" ]] || {
    echo -e "${R}No pude obtener slowdns + install.sh.${Z}"
    echo -e "${Y}Revisá tu conexion, o subí el tar.gz a /root y reintentá. (arch: $(uname -m))${Z}"
    exit 1
}
chmod +x "$DIR/slowdns" "$DIR/install.sh"

# --- uninstall --------------------------------------------------------------
if [[ "${1:-}" == "uninstall" ]]; then
    bash "$DIR/install.sh" uninstall
    exit 0
fi

# --- claves existentes: restaurar o generar nuevas -------------------------
SVC_FILE=/etc/systemd/system/slowdns.service
KEYS_MSG="nuevas (generadas ahora)"

# guarda claves/config viejas en una carpeta fechada (nunca se borran)
archive_old(){
    local bk="$DIR/keys-backup-$(date +%Y%m%d-%H%M%S)" f
    mkdir -p "$bk"
    for f in server.key server.pub slowdns.env; do
        [[ -e "$DIR/$f" ]] && mv -f "$DIR/$f" "$bk/"
    done
    chmod 700 "$bk"
    echo -e "${Y}   Lo anterior quedó guardado en: $bk${Z}"
}

# sin env ni servicio, install.sh arranca de cero y genera claves nuevas
reset_service(){
    if [[ -f "$SVC_FILE" ]]; then
        systemctl stop slowdns 2>/dev/null || true
        systemctl disable slowdns 2>/dev/null || true
        rm -f "$SVC_FILE"; systemctl daemon-reload 2>/dev/null || true
    fi
}

if [[ -n "$KEYS_BAK" ]]; then
    clear 2>/dev/null || true
    line
    echo -e "${Y}Se detectó server.pub y server.key en $DIR${Z}"
    echo -e "   Pubkey: ${G}$(cat "$KEYS_BAK/server.pub")${Z}"
    line
    read -r -p "$(echo -e "${C}¿Restaurar? (usar estas claves) [S/n]: ${Z}")" RESP
    case "${RESP,,}" in
        n|no)
            echo -e "${Y}Se generarán claves NUEVAS (los clientes tendrán que cambiar la pubkey).${Z}"
            reset_service
            archive_old
            ;;
        *)
            # reponer las originales con dueño/permisos que exige install.sh
            install -o root -g root -m 0600 "$KEYS_BAK/server.key" "$DIR/server.key"
            install -o root -g root -m 0644 "$KEYS_BAK/server.pub" "$DIR/server.pub"
            # si ya hay config, que apunte a esta clave privada
            [[ -f "$DIR/slowdns.env" ]] && \
                sed -i -E "s|^SLOWDNS_PRIVKEY_FILE=.*|SLOWDNS_PRIVKEY_FILE=\"$DIR/server.key\"|" "$DIR/slowdns.env"
            KEYS_MSG="restauradas (las mismas de antes)"
            echo -e "${G}Claves restauradas. La pubkey no cambia.${Z}"
            ;;
    esac
    sleep 1
elif [[ -e "$DIR/server.key" || -e "$DIR/server.pub" ]]; then
    # falta una de las dos (o está vacía): install.sh fallaría, así que se aparta
    echo -e "${R}Hay solo una de las claves (server.key / server.pub) o está vacía.${Z}"
    echo -e "${Y}No se puede restaurar un par incompleto: se generarán claves nuevas.${Z}"
    reset_service
    archive_old
    sleep 2
fi

# --- prompts (estilo imagen) -----------------------------------------------
clear 2>/dev/null || true
line
echo -e "         ${G}ARKEY SlowDNS - Instalador${Z}"
line
echo -e "${Y}[i]${Z} Necesitás tener creados en tu DNS (Cloudflare u otro, en nube GRIS / solo-DNS):"
echo    "    - Un registro A  (apuntando a la IP de este VPS)"
echo    "    - Un registro NS (apuntando a ese registro A)"
echo
read -r -p "$(echo -e "${C}1) Dominio con el registro A (ej: slow.tudominio.com): ${Z}")" A_DOM
read -r -p "$(echo -e "${C}2) Dominio con el registro NS / Nameserver (ej: ns1.tudominio.com): ${Z}")" NS_DOM
read -r -p "$(echo -e "${C}Puerto SSH del servidor [22]: ${Z}")" SSHPORT
SSHPORT="${SSHPORT:-22}"

A_DOM="${A_DOM// /}"; NS_DOM="${NS_DOM// /}"
[[ -n "$A_DOM" && -n "$NS_DOM" ]] || { echo -e "${R}Faltan dominios. Abortado.${Z}"; exit 1; }
[[ "$SSHPORT" =~ ^[0-9]+$ ]] || { echo -e "${R}Puerto SSH invalido.${Z}"; exit 1; }

# --- aplicar la config entrada sin romper el instalador --------------------
if [[ -f "$DIR/slowdns.env" ]]; then
    # actualizar dominio/upstream IN-PLACE (borrar el env rompe check_unit)
    sed -i -E "s|^SLOWDNS_DOMAIN=.*|SLOWDNS_DOMAIN=\"$NS_DOM\"|" "$DIR/slowdns.env"
    sed -i -E "s|^SLOWDNS_UPSTREAM_ADDR=.*|SLOWDNS_UPSTREAM_ADDR=\"127.0.0.1:$SSHPORT\"|" "$DIR/slowdns.env"
    echo -e "${Y}Config actualizada (NS=$NS_DOM, SSH=$SSHPORT); conservo las claves.${Z}"
elif [[ -f "$SVC_FILE" ]]; then
    # estado inconsistente (servicio sin su env): limpiar para reinstalar fresco
    echo -e "${Y}Limpiando servicio previo sin config...${Z}"
    systemctl stop slowdns 2>/dev/null || true
    systemctl disable slowdns 2>/dev/null || true
    rm -f "$SVC_FILE"; systemctl daemon-reload 2>/dev/null || true
fi

# --- liberar el puerto 53 (apagar systemd-resolved/otro DNS) ---------------
free_port_53

# --- correr el install.sh oficial, alimentando sus prompts ------------------
#   new_config pregunta: Listener IP / UDP port / SlowDNS domain / upstream
echo -e "${C}Instalando y levantando el servicio...${Z}"
printf 'auto\n53\n%s\n127.0.0.1:%s\n' "$NS_DOM" "$SSHPORT" | bash "$DIR/install.sh" install

# --- salida: IP, registros DNS a crear y public key ------------------------
IP="$(curl -4 -fsSL --max-time 8 ifconfig.me 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}')"
PUB="$(cat "$DIR/server.pub" 2>/dev/null || echo '(no encontrado)')"
echo
echo -e "${G}✅ DATOS DE CONEXION SLOWDNS${Z}"
echo    "──────────────────────────────"
echo -e "🌐 Nameserver (NS):         ${G}$NS_DOM${Z}"
echo -e "🖥️  Host:Puerto SSH (app):  ${G}$A_DOM:53${Z}"
echo -e "🔌 Puerto SlowDNS:          53 (UDP)"
echo -e "🔑 Pubkey:                  ${G}$PUB${Z}"
echo -e "🗝️  Claves:                  $KEYS_MSG"
echo
echo -e "ℹ️  En la app: el NS va en el campo 'Nameserver' y '$A_DOM:53' en el campo"
echo    "   'Host:puerto SSH'. No son el mismo dato, no los mezcles."
echo
echo -e "📌 Revisá que en tu DNS (nube GRIS / solo DNS) tengas:"
echo -e "   • Tipo A  : $A_DOM  →  $IP"
echo -e "   • Tipo NS : $NS_DOM  →  $A_DOM"
echo
echo -e "${C}Estado:${Z} systemctl status slowdns   ${C}Logs:${Z} journalctl -u slowdns -f   ${C}Quitar:${Z} bash $0 uninstall"
