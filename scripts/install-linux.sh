#!/usr/bin/env bash
# Instala Arkon en cualquier Linux (Arch/Omarchy, Fedora, Ubuntu…) a partir del .tar.gz,
# solo para tu usuario y sin sudo. Lo agrega al lanzador de aplicaciones.
#
# Uso:  bash scripts/install-linux.sh Arkon-linux-arm64-<versión>.tar.gz
#       bash scripts/install-linux.sh --desinstalar
set -euo pipefail

APP_DIR="${HOME}/.local/share/arkon-editor"
BIN="${HOME}/.local/bin/arkon"
DESKTOP="${HOME}/.local/share/applications/arkon.desktop"
ICON="${HOME}/.local/share/icons/hicolor/512x512/apps/arkon.png"

if [[ "${1:-}" == "--desinstalar" ]]; then
  rm -rf "${APP_DIR}" "${BIN}" "${DESKTOP}" "${ICON}"
  echo "Arkon desinstalado. Tus ajustes siguen en ~/.config/Arkon y ~/.arkon-editor (bórralos si quieres)."
  exit 0
fi

TAR="${1:-}"
if [[ -z "${TAR}" ]]; then
  TAR="$( ls -t "$( dirname "$0" )"/../dist/Arkon-linux-*.tar.gz 2>/dev/null | head -1 || true )"
fi
[[ -f "${TAR}" ]] || { echo "Indica el archivo: bash scripts/install-linux.sh Arkon-linux-<arch>-<versión>.tar.gz" >&2; exit 1; }

ARCH="$( uname -m )"
case "${TAR}" in
  *arm64*) [[ "${ARCH}" == "aarch64" ]] || { echo "Ese archivo es para ARM64 y esta computadora es ${ARCH}." >&2; exit 1; } ;;
  *x64*)   [[ "${ARCH}" == "x86_64" ]]  || { echo "Ese archivo es para x64 y esta computadora es ${ARCH}." >&2; exit 1; } ;;
esac

# En máquinas virtuales (Omarchy en Mac, Parallels, UTM…) la aceleración gráfica hace que la terminal
# parpadee o que el editor se congele: ahí Arkon se abre sin GPU. Forzar con ARKON_GPU=on u off.
GPU_FLAGS=""
if [[ "${ARKON_GPU:-auto}" == "off" ]] || { [[ "${ARKON_GPU:-auto}" == "auto" ]] && command -v systemd-detect-virt >/dev/null && systemd-detect-virt --vm -q; }; then
  GPU_FLAGS="--disable-gpu"
  echo "› Arkon se abrirá sin aceleración gráfica (más estable en máquinas virtuales como Omarchy en Mac)"
fi

echo "› Instalando en ${APP_DIR}"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}" "$( dirname "${BIN}" )" "$( dirname "${DESKTOP}" )" "$( dirname "${ICON}" )"
tar -xzf "${TAR}" -C "${APP_DIR}"
rm -f "${BIN}"
cat > "${BIN}" <<LAUNCH
#!/usr/bin/env bash
exec "${APP_DIR}/bin/arkon" ${GPU_FLAGS} "\$@"
LAUNCH
chmod +x "${BIN}"
cp "${APP_DIR}/resources/app/resources/linux/code.png" "${ICON}"

cat > "${DESKTOP}" <<DESK
[Desktop Entry]
Name=Arkon
Comment=Editor de código con agentes de IA integrados
GenericName=Editor de código
Exec=${APP_DIR}/arkon --ozone-platform-hint=auto ${GPU_FLAGS} %F
Icon=arkon
Type=Application
StartupNotify=false
StartupWMClass=Arkon
Categories=TextEditor;Development;IDE;
MimeType=text/plain;inode/directory;
Keywords=arkon;vscode;code;editor;
DESK
command -v update-desktop-database >/dev/null && update-desktop-database "$( dirname "${DESKTOP}" )" >/dev/null 2>&1 || true

echo "Listo. Ábrelo desde el lanzador (busca \"Arkon\") o con:  arkon ."
case ":${PATH}:" in *":${HOME}/.local/bin:"*) ;; *) echo "Nota: agrega ~/.local/bin a tu PATH para usar el comando arkon." ;; esac
