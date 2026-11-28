#!/usr/bin/env bash
# Actualiza el editor a la última versión de VSCodium (y por tanto de VS Code).
#
# 1. Fija en upstream.json el último commit de VSCodium y su versión de VS Code.
# 2. Regenera los temas de Arkon a partir de los temas oficiales de esa versión.
# 3. Comprueba que nuestros parches siguen aplicando.
# Después: revisa los cambios con git diff, compila con GitHub Actions y prueba antes de publicar.
set -euo pipefail

ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
TMP="$( mktemp -d )"
trap 'rm -rf "${TMP}"' EXIT

REPO="$( jq -r '.vscodium.repo' "${ROOT}/upstream.json" )"
echo "› Último VSCodium"
git clone -q --depth 1 "${REPO}" "${TMP}/vscodium"
COMMIT="$( git -C "${TMP}/vscodium" rev-parse HEAD )"
VSCODE="$( jq -c . "${TMP}/vscodium/upstream/stable.json" )"
TAG="$( jq -r .tag <<< "${VSCODE}" )"

echo "› VS Code ${TAG}"
git clone -q --depth 1 --branch "${TAG}" --filter=blob:none --sparse https://github.com/microsoft/vscode.git "${TMP}/vscode"
git -C "${TMP}/vscode" sparse-checkout set --no-cone /extensions/theme-defaults/ /src/vs/workbench/services/themes/

echo "› Temas"
python3 "${ROOT}/scripts/generate-theme.py" "${TMP}/vscode"

echo "› Parches"
for p in "${ROOT}"/branding/patches/*.patch; do
  if git -C "${TMP}/vscode" apply --check "${p}"; then
    echo "  ok  $( basename "${p}" )"
  else
    echo "  FALLA $( basename "${p}" ): hay que rehacerlo para VS Code ${TAG}" >&2
    exit 1
  fi
done

jq --arg c "${COMMIT}" --argjson v "${VSCODE}" '.vscodium.commit = $c | .vscode = $v' "${ROOT}/upstream.json" > "${TMP}/u.json"
mv "${TMP}/u.json" "${ROOT}/upstream.json"
echo "Listo: VSCodium ${COMMIT:0:10}, VS Code ${TAG}"
