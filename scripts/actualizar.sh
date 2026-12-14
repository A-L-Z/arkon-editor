#!/usr/bin/env bash
# Actualiza Arkon en Linux (Omarchy, Arch, Ubuntu…) con un solo comando:
#   · Si la última versión de Arkon ya está publicada en Releases, la descarga (un par de minutos),
#     comprueba su huella SHA-256 y la instala.
#   · Si todavía no está publicada (o pasas --compilar), la compila en GitHub Actions solo para tu
#     tipo de computadora (10–20 minutos), la descarga y la instala.
#
# Requisitos: gh (GitHub CLI) con sesión iniciada →  gh auth login
# Uso:
#   bash <(curl -fsSL https://raw.githubusercontent.com/A-L-Z/arkon-editor/main/scripts/actualizar.sh)
set -euo pipefail

REPO="${ARKON_EDITOR_REPO:-A-L-Z/arkon-editor}"
case "$( uname -m )" in
  aarch64|arm64) PLAT="linux-arm64" ;;
  x86_64) PLAT="linux-x64" ;;
  *) echo "Arquitectura no soportada: $( uname -m )" >&2; exit 1 ;;
esac

FORCE=""; [[ "${1:-}" == "--compilar" ]] && FORCE=1
ARCH="${PLAT#linux-}"

install_tar() {
  echo "› Cerrando Arkon si está abierto…"
  pkill -f '[a]rkon-editor/arkon' 2>/dev/null || true
  sleep 1
  git clone -q --depth 1 "https://github.com/${REPO}" "${TMP}/src"
  bash "${TMP}/src/scripts/install-linux.sh" "$1"
  echo "Arkon actualizado. Ábrelo con Super + Espacio → Arkon, o: arkon ."
}
TMP="$( mktemp -d )"
trap 'rm -rf "${TMP}"' EXIT

# Camino rápido: la versión ya publicada (no hace falta GitHub CLI)
if [[ -z "${FORCE}" ]] && command -v curl >/dev/null; then
  LATEST_ARKON="$( curl -fsSL https://api.github.com/repos/A-L-Z/arkon/releases/latest 2>/dev/null | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1 || true )"
  LATEST_ED="$( curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" 2>/dev/null | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -1 || true )"
  if [[ -n "${LATEST_ED}" && "${LATEST_ED}" == "${LATEST_ARKON}" ]]; then
    BASE="https://github.com/${REPO}/releases/download/${LATEST_ED}"
    NAME="Arkon-Linux-${ARCH}.tar.gz"
    echo "› Descargando Arkon ${LATEST_ED} (${PLAT})…"
    if curl -fsSL -o "${TMP}/${NAME}" "${BASE}/${NAME}" && curl -fsSL -o "${TMP}/SHA256SUMS" "${BASE}/SHA256SUMS"; then
      ( cd "${TMP}" && grep " ${NAME}\$" SHA256SUMS | sha256sum -c - >/dev/null ) || { echo "La huella SHA-256 no coincide; no se instala." >&2; exit 1; }
      install_tar "${TMP}/${NAME}"
      exit 0
    fi
    echo "› Esa versión no trae paquete para ${PLAT}; se compila…"
  else
    echo "› La versión ${LATEST_ARKON:-nueva} todavía no está publicada para descargar; se compila para tu computadora…"
  fi
fi

command -v gh >/dev/null || { echo "Falta GitHub CLI. Instálalo (Omarchy/Arch: sudo pacman -S github-cli) y ejecuta: gh auth login" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "Inicia sesión primero: gh auth login --web" >&2; exit 1; }

echo "› Compilando Arkon para ${PLAT} en GitHub…"
BEFORE="$( gh run list -R "${REPO}" --workflow build.yml -L 1 --json databaseId -q '.[0].databaseId' 2>/dev/null || true )"
gh workflow run build.yml -R "${REPO}" -f plataformas="${PLAT}"
RUN=""
for _ in $( seq 1 30 ); do
  sleep 4
  RUN="$( gh run list -R "${REPO}" --workflow build.yml -L 1 --json databaseId -q '.[0].databaseId' )"
  [[ -n "${RUN}" && "${RUN}" != "${BEFORE}" ]] && break
done
[[ -n "${RUN}" && "${RUN}" != "${BEFORE}" ]] || { echo "No apareció la compilación en GitHub. Revisa: https://github.com/${REPO}/actions" >&2; exit 1; }

echo "› Esperando a que termine (puedes dejar esta terminal abierta)…"
if ! gh run watch "${RUN}" -R "${REPO}" --exit-status --interval 30 >/dev/null; then
  echo "La compilación falló. Detalles:" >&2
  gh run view "${RUN}" -R "${REPO}" --log-failed | tail -60 >&2
  exit 1
fi

echo "› Descargando…"
gh run download "${RUN}" -R "${REPO}" -n "arkon-${PLAT}" -D "${TMP}/build"
TAR="$( find "${TMP}/build" -name 'Arkon-linux-*.tar.gz' | head -1 )"
[[ -f "${TAR}" ]] || { echo "No se encontró el paquete en la descarga." >&2; exit 1; }
install_tar "${TAR}"
