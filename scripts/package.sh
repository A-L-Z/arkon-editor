#!/usr/bin/env bash
# Crea los instaladores a partir de la aplicación ya compilada (scripts/build.sh lo llama al final).
#   macOS   → Arkon-darwin-<arch>.dmg y .zip
#   Linux   → arkon_<versión>_<arch>.deb y Arkon-linux-<arch>.tar.gz
#   Windows → ArkonUserSetup-<arch>.exe y Arkon-win32-<arch>.zip
set -euo pipefail

ROOT="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
WORK_DIR="${WORK_DIR:-${ROOT}/work}"
cd "${WORK_DIR}/vscodium"
# shellcheck disable=SC1091
source ../arkon.env
# shellcheck disable=SC1091
source ../build.env

DIST="${ROOT}/dist"
mkdir -p "${DIST}"
V="${RELEASE_VERSION}"
A="${VSCODE_ARCH}"

case "${OS_NAME}" in
  osx)
    APP_DIR="VSCode-darwin-${A}"
    PLIST="${APP_DIR}/Arkon.app/Contents/Info.plist"
    # macOS exige este texto para pedir el micrófono (dictado de Arkon); VS Code solo lo añade al firmar.
    plutil -replace NSMicrophoneUsageDescription -string "Arkon usa el micrófono para el dictado por voz. El audio se transcribe en tu Mac y no se envía a ningún sitio." "${PLIST}"
    WHISPER_BIN="${APP_DIR}/Arkon.app/Contents/Resources/app/extensions/arkon/bin/whisper-cli"
    if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
      [[ -f "${WHISPER_BIN}" ]] && codesign --force --sign - "${WHISPER_BIN}"
      # Sin certificado de Apple: firma local (ad-hoc). Sin ella, macOS dice que la app "está dañada".
      echo "› Firma local (ad-hoc)"
      codesign --force --deep --sign - "${APP_DIR}/Arkon.app"
    fi
    echo "› ZIP"
    ( cd "${APP_DIR}" && ditto -c -k --sequesterRsrc --keepParent Arkon.app "${DIST}/Arkon-darwin-${A}-${V}.zip" )
    echo "› DMG"
    STAGE="$( mktemp -d )"
    cp -R "${APP_DIR}/Arkon.app" "${STAGE}/"
    ln -s /Applications "${STAGE}/Aplicaciones"
    hdiutil create -volname "Arkon" -srcfolder "${STAGE}" -ov -format UDZO "${DIST}/Arkon-darwin-${A}-${V}.dmg"
    rm -rf "${STAGE}"
    ;;
  linux)
    echo "› TAR"
    tar -czf "${DIST}/Arkon-linux-${A}-${V}.tar.gz" -C "VSCode-linux-${A}" .
    if command -v dpkg-deb >/dev/null && command -v fakeroot >/dev/null; then
      echo "› DEB"
      # El .deb es opcional (para Ubuntu/Debian). Su paso descarga una herramienta desde GitHub que a veces
      # responde "429 Too Many Requests" o "503": se reintenta con esperas cada vez más largas y, si sigue fallando, se continúa con el .tar.gz.
      DEB_OK=no
      for intento in 1 2 3 4 5; do
        if [[ "${intento}" != 1 ]]; then
          ESPERA=$(( 30 * 2 ** (intento - 2) ))
          echo "  El .deb falló; intento ${intento}/5 en ${ESPERA} s…"
          rm -f /tmp/dpkg-shlibdeps.pl # si la descarga falló, aquí quedó guardada la página de error
          sleep "${ESPERA}"
        fi
        if ( cd vscode && npm run gulp "vscode-linux-${A}-prepare-deb" && npm run gulp "vscode-linux-${A}-build-deb" ); then DEB_OK=yes; break; fi
      done
      if [[ "${DEB_OK}" == "yes" ]]; then
        find vscode/.build/linux/deb -name '*.deb' -exec mv {} "${DIST}/" \;
      else
        echo "::warning::No se pudo crear el .deb; el .tar.gz sí está listo (sirve para cualquier Linux)."
      fi
    else
      echo "› DEB omitido (no hay dpkg-deb; en Arch/Omarchy usa scripts/install-linux.sh)"
    fi
    if command -v rpmbuild >/dev/null; then
      echo "› RPM (Fedora, openSUSE)"
      if ( cd vscode && npm run gulp "vscode-linux-${A}-prepare-rpm" && npm run gulp "vscode-linux-${A}-build-rpm" ); then
        find vscode/.build/linux/rpm -name '*.rpm' -exec mv {} "${DIST}/" \;
      else
        echo "::warning::No se pudo crear el .rpm; el .tar.gz sí está listo."
      fi
    fi
    ;;
  windows)
    echo "› ZIP"
    if command -v 7z >/dev/null; then
      7z a -tzip "${DIST}/Arkon-win32-${A}-${V}.zip" -x!CodeSignSummary*.md -x!tools "./VSCode-win32-${A}/*" -r > /dev/null
    else
      powershell -NoProfile -Command "Compress-Archive -Path 'VSCode-win32-${A}\*' -DestinationPath '${DIST}\Arkon-win32-${A}-${V}.zip' -Force"
    fi
    echo "› Instalador"
    if ( cd vscode && npm run gulp "vscode-win32-${A}-inno-updater" && npm run gulp "vscode-win32-${A}-user-setup" ); then
      mv "vscode/.build/win32-${A}/user-setup/VSCodeSetup.exe" "${DIST}/ArkonUserSetup-${A}-${V}.exe"
    else
      echo "::warning::No se pudo crear el instalador .exe; el .zip sí está listo (se descomprime y se ejecuta Arkon.exe)."
    fi
    ;;
esac

echo "Instaladores en ${DIST}:"
ls -1 "${DIST}"
