#!/usr/bin/env bash
# Compila el editor Arkon para el sistema y la arquitectura actuales y deja los instaladores en dist/.
#
# Uso:  scripts/build.sh
# Requisitos: ver "Compilar en tu computadora" en el README.
#
# Variables opcionales:
#   VSCODE_ARCH          x64 | arm64 (por defecto, la de esta computadora)
#   SKIP_PREPARE=yes     reutiliza work/vscodium sin volver a descargar ni preparar
#   MAX_OLD_SPACE_SIZE   memoria para Node en MB (por defecto 8192)
set -euo pipefail

ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
export WORK_DIR="${WORK_DIR:-${ROOT}/work}"

if [[ "${SKIP_PREPARE:-no}" != "yes" ]]; then
  bash "${ROOT}/scripts/prepare.sh"
fi

cd "${WORK_DIR}/vscodium"
# shellcheck disable=SC1091
source ../arkon.env

if [[ -z "${OS_NAME:-}" ]]; then
  case "$( uname -s )" in
    Darwin) export OS_NAME="osx" ;;
    MINGW*|MSYS*|CYGWIN*) export OS_NAME="windows" ;;
    *) export OS_NAME="linux" ;;
  esac
fi
if [[ -z "${VSCODE_ARCH:-}" ]]; then
  case "$( uname -m )" in
    arm64|aarch64) export VSCODE_ARCH="arm64" ;;
    *) export VSCODE_ARCH="x64" ;;
  esac
fi
export MAX_OLD_SPACE_SIZE="${MAX_OLD_SPACE_SIZE:-8192}"
export NODE_OPTIONS="--max-old-space-size=${MAX_OLD_SPACE_SIZE}"
[[ "${OS_NAME}" == "linux" ]] && export VSCODE_SKIP_NODE_VERSION_CHECK="yes"

echo "› Compilando Arkon para ${OS_NAME}-${VSCODE_ARCH}"

# Los scripts de VSCodium se ejecutan con "source" porque comparten variables entre sí.
set +u
# shellcheck disable=SC1091
. ./get_repo.sh
# shellcheck disable=SC1091
. ./version.sh
# shellcheck disable=SC1091
. ./build.sh
set -u

cd "${WORK_DIR}/vscodium"
{
  echo "export RELEASE_VERSION=\"${RELEASE_VERSION}\""
  echo "export OS_NAME=\"${OS_NAME}\""
  echo "export VSCODE_ARCH=\"${VSCODE_ARCH}\""
} > ../build.env

bash "${ROOT}/scripts/package.sh"
