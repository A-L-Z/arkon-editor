#!/usr/bin/env bash
# Prepara el código de VSCodium con la identidad de Arkon.
#
# 1. Descarga VSCodium en la versión fijada en upstream.json.
# 2. Le aplica la identidad de Arkon: nombre, iconos, tema, parches propios.
# 3. Integra la extensión Arkon de fábrica, con el chat en la barra lateral derecha.
#
# Variables opcionales:
#   ARKON_EXTENSION_DIR  carpeta del proyecto de la extensión (predeterminado: ../arkon)
#   GH_REPO_PATH         repositorio de GitHub del editor, p. ej. "mialias/arkon-editor"
#   WORK_DIR             carpeta de trabajo (predeterminado: ./work)
set -euo pipefail

ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
WORK_DIR="${WORK_DIR:-${ROOT}/work}"
ARKON_EXTENSION_DIR="${ARKON_EXTENSION_DIR:-${ROOT}/../arkon}"
GH_REPO_PATH="${GH_REPO_PATH:-arkon-dev/arkon-editor}"
VSC="${WORK_DIR}/vscodium"

for tool in git jq node cmake; do
  command -v "${tool}" >/dev/null || { echo "Falta ${tool}. Instálalo y vuelve a intentarlo." >&2; exit 1; }
done
if [[ ! -f "${ARKON_EXTENSION_DIR}/package.json" ]]; then
  echo "No encontré la extensión Arkon en ${ARKON_EXTENSION_DIR}. Indica su carpeta con ARKON_EXTENSION_DIR=..." >&2
  exit 1
fi

VSCODIUM_REPO="$( jq -r '.vscodium.repo' "${ROOT}/upstream.json" )"
VSCODIUM_COMMIT="$( jq -r '.vscodium.commit' "${ROOT}/upstream.json" )"

echo "› Descargando VSCodium ${VSCODIUM_COMMIT:0:10}"
rm -rf "${VSC}"
mkdir -p "${VSC}"
git -C "${VSC}" init -q
git -C "${VSC}" remote add origin "${VSCODIUM_REPO}"
git -C "${VSC}" fetch -q --depth 1 origin "${VSCODIUM_COMMIT}"
git -C "${VSC}" checkout -q FETCH_HEAD

echo "› Identidad (product.json)"
jq -s --arg repo "${GH_REPO_PATH}" '
  .[0] * .[1]
  | .licenseUrl = ("https://github.com/" + $repo + "/blob/main/LICENSE")
  | .reportIssueUrl = ("https://github.com/" + $repo + "/issues/new")
' "${VSC}/product.json" "${ROOT}/branding/product.json" > "${VSC}/product.json.tmp"
mv "${VSC}/product.json.tmp" "${VSC}/product.json"

echo "› Nombres en los scripts de VSCodium"
# URLs primero, luego el nombre. Los valores de product.json que VSCodium fija aquí quedan
# reemplazados después por los nuestros (su product.json se combina al final).
sed -i.bak \
  -e "s|github.com/VSCodium/vscodium-insiders|github.com/${GH_REPO_PATH}|g" \
  -e "s|github.com/VSCodium/versions|github.com/${GH_REPO_PATH}|g" \
  -e "s|https://github.com/VSCodium/vscodium#download-install|https://github.com/${GH_REPO_PATH}|g" \
  -e "s|github.com/VSCodium/vscodium|github.com/${GH_REPO_PATH}|g" \
  -e "s|https://vscodium.com/img/vscodium.png|https://raw.githubusercontent.com/${GH_REPO_PATH}/main/docs/iconos.png|g" \
  -e "s|https://vscodium.com|https://github.com/${GH_REPO_PATH}|g" \
  -e "s|VSCodium Team https://github.com/VSCodium/vscodium/graphs/contributors|Arkon|g" \
  -e "s|VSCodium Team|Arkon|g" \
  -e "s|s/code-oss/codium/|s/code-oss/arkon/|g" \
  -e "s|VSCodium|Arkon|g" \
  "${VSC}/prepare_vscode.sh"
rm -f "${VSC}/prepare_vscode.sh.bak"
echo "[]" > "${VSC}/announcements-builtin.json"
echo "[]" > "${VSC}/announcements-extra.json"

echo "› Iconos, tema y textos de Linux"
cp -R "${ROOT}/branding/overlay/." "${VSC}/src/stable/"
LINUX_RES="${VSC}/src/stable/resources/linux"
sed -i.bak -e 's|Keywords=vscodium;codium;vscode;|Keywords=arkon;vscode;code;editor;|' "${LINUX_RES}/code.desktop" "${LINUX_RES}/code-url-handler.desktop"
sed -i.bak \
  -e "s|https://www.vscodium.com/img/vscodium.png|https://raw.githubusercontent.com/${GH_REPO_PATH}/main/docs/iconos.png|g" \
  -e "s|https://www.vscodium.com|https://github.com/${GH_REPO_PATH}|g" \
  -e "s|<summary>VSCodium. Code editing. Redefined.</summary>|<summary>Arkon. Editor de código con agentes de IA integrados.</summary>|" \
  -e "s|<p>VSCodium is a community-driven, freely-licensed binary distribution of Microsoft's editor VS Code.</p>|<p>Arkon es un editor de código basado en VS Code (vía VSCodium) con el agente Arkon integrado.</p>|" \
  -e "s|VSCodium|Arkon|g" \
  "${LINUX_RES}/code.appdata.xml"
rm -f "${LINUX_RES}"/*.bak

echo "› Parches propios"
mkdir -p "${VSC}/patches/user"
cp "${ROOT}"/branding/patches/*.patch "${VSC}/patches/user/"

echo "› Extensión Arkon integrada"
EXT="${VSC}/src/stable/extensions/arkon"
rm -rf "${EXT}"
mkdir -p "${EXT}"
for item in package.json package.nls.json package.nls.es.json i18n README.md CHANGELOG.md LICENSE SECURITY.md extension.js src lib media images/icon.png; do
  if [[ -e "${ARKON_EXTENSION_DIR}/${item}" ]]; then
    mkdir -p "$( dirname "${EXT}/${item}" )"
    cp -R "${ARKON_EXTENSION_DIR}/${item}" "${EXT}/${item}"
  fi
done
# En el editor, el chat va en la barra lateral derecha (como en Cursor) en lugar de la barra de actividad.
node -e '
  const fs = require("fs"); const f = process.argv[1];
  const p = JSON.parse(fs.readFileSync(f, "utf8"));
  const vc = p.contributes.viewsContainers || {};
  vc.secondarySidebar = (vc.secondarySidebar || []).concat(vc.activitybar || []);
  delete vc.activitybar;
  p.contributes.viewsContainers = vc;
  delete p.scripts;
  fs.writeFileSync(f, JSON.stringify(p, null, 2) + "\n");
' "${EXT}/package.json"

# Solo la extensión Arkon puede usar el micrófono (ver branding/patches/arkon-02-microphone.patch)
ARKON_ID="$( node -p 'const p=require(process.argv[1]); (p.publisher + "." + p.name).toLowerCase()' "${EXT}/package.json" )"
jq --arg id "${ARKON_ID}" '.arkonMicrophoneExtensions = [$id]' "${VSC}/product.json" > "${VSC}/product.json.tmp"
mv "${VSC}/product.json.tmp" "${VSC}/product.json"
echo "  micrófono permitido para: ${ARKON_ID}"

# Versión publicada y repositorio de actualizaciones (la extensión avisa cuando hay una nueva).
# Sin ARKON_EDITOR_VERSION queda como compilación de desarrollo y no busca actualizaciones.
jq --arg v "${ARKON_EDITOR_VERSION:-dev}" --arg repo "${GH_REPO_PATH:-A-L-Z/arkon-editor}" \
  '.arkonVersion = $v | .arkonUpdateRepo = $repo' "${VSC}/product.json" > "${VSC}/product.json.tmp"
mv "${VSC}/product.json.tmp" "${VSC}/product.json"
echo "  versión del editor: ${ARKON_EDITOR_VERSION:-dev}"

# Dictado local: whisper.cpp compilado e incluido dentro de la extensión
if [[ "${SKIP_WHISPER:-no}" != "yes" ]]; then
  echo "› whisper.cpp (dictado local)"
  WHISPER_REPO="$( jq -r '.whisper.repo' "${ROOT}/upstream.json" )"
  WHISPER_TAG="$( jq -r '.whisper.tag' "${ROOT}/upstream.json" )"
  WSRC="${WORK_DIR}/whisper.cpp"
  if [[ ! -d "${WSRC}/.git" ]] || [[ "$( git -C "${WSRC}" describe --tags 2>/dev/null )" != "${WHISPER_TAG}" ]]; then
    rm -rf "${WSRC}"
    git clone -q --depth 1 --branch "${WHISPER_TAG}" "${WHISPER_REPO}" "${WSRC}"
  fi
  CMAKE_ARGS=(-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF
              -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_SERVER=OFF -DWHISPER_SDL2=OFF)
  [[ "$( uname -s )" == "Darwin" ]] && CMAKE_ARGS+=(-DCMAKE_OSX_DEPLOYMENT_TARGET=12.0)
  cmake -S "${WSRC}" -B "${WSRC}/build" "${CMAKE_ARGS[@]}" > "${WORK_DIR}/whisper-cmake.log"
  cmake --build "${WSRC}/build" --config Release --target whisper-cli -j 4 > "${WORK_DIR}/whisper-build.log"
  mkdir -p "${EXT}/bin"
  for candidate in "${WSRC}/build/bin/whisper-cli" "${WSRC}/build/bin/Release/whisper-cli.exe" "${WSRC}/build/bin/whisper-cli.exe"; do
    if [[ -f "${candidate}" ]]; then cp "${candidate}" "${EXT}/bin/"; fi
  done
  ls "${EXT}"/bin/whisper-cli* >/dev/null || { echo "No se pudo compilar whisper.cpp (revisa work/whisper-build.log)" >&2; exit 1; }
  cp "${WSRC}/LICENSE" "${EXT}/bin/WHISPER-LICENSE.txt"
  echo "  incluido: $( ls "${EXT}"/bin/whisper-cli* )"
fi

# Variables que usan los scripts de VSCodium
cat > "${WORK_DIR}/arkon.env" <<EOF
export APP_NAME="Arkon"
export BINARY_NAME="arkon"
export ORG_NAME="Arkon"
export GH_REPO_PATH="${GH_REPO_PATH}"
export ASSETS_REPOSITORY="${GH_REPO_PATH}"
export VSCODE_QUALITY="stable"
export DISABLE_UPDATE="yes"
export SHOULD_BUILD="yes"
export SHOULD_BUILD_REH="no"
export SHOULD_BUILD_REH_WEB="no"
export SHOULD_BUILD_CLI="no"
export CI_BUILD="no"
export VSCODE_LATEST="no"
EOF

echo "Listo: ${VSC}"
