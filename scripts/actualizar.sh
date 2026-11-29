#!/usr/bin/env bash
# Actualiza Arkon en Linux (Omarchy, Arch, Ubuntu…) con un solo comando:
#   1. Compila la última versión en GitHub Actions (solo para tu tipo de computadora).
#   2. Espera a que termine (unos 10–20 minutos).
#   3. La descarga, cierra Arkon si está abierto y la instala.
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

TMP="$( mktemp -d )"
trap 'rm -rf "${TMP}"' EXIT
echo "› Descargando…"
gh run download "${RUN}" -R "${REPO}" -n "arkon-${PLAT}" -D "${TMP}/build"
git clone -q --depth 1 "https://github.com/${REPO}" "${TMP}/src"

TAR="$( find "${TMP}/build" -name 'Arkon-linux-*.tar.gz' | head -1 )"
[[ -f "${TAR}" ]] || { echo "No se encontró el paquete en la descarga." >&2; exit 1; }

echo "› Cerrando Arkon si está abierto…"
pkill -f '[a]rkon-editor/arkon' 2>/dev/null || true
sleep 1

bash "${TMP}/src/scripts/install-linux.sh" "${TAR}"
echo "Arkon actualizado. Ábrelo con Super + Espacio → Arkon, o: arkon ."
