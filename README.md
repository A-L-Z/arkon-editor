# Arkon (editor)

Arkon es un editor de código basado en VS Code, a través de [VSCodium](https://github.com/VSCodium/vscodium), con el agente Arkon integrado de fábrica.

- **Distribución como la de Zed.** El chat de Arkon está siempre a la izquierda (420 px), los archivos del proyecto a la derecha y el código en el centro. No hay barra de actividad: los paneles se abren con los botones de la barra inferior (archivos, búsqueda, git, depuración y extensiones a la izquierda; terminal, chat y ajustes a la derecha). El chat propio de VS Code no aparece.
- **Dictado de verdad.** Pulsas el micrófono, hablas y el texto aparece en el chat. Se transcribe en tu computadora con [whisper.cpp](https://github.com/ggml-org/whisper.cpp), que va incluido en la app. El audio no sale de tu computadora. Solo el panel de Arkon puede usar el micrófono, y solo para audio.
- **Compatible con extensiones de VS Code.** Las instala desde [Open VSX](https://open-vsx.org), la tienda abierta que usan Cursor, Windsurf, Kiro y Antigravity.
- **Identidad propia.** Tiene nombre, iconos y temas monocromos (*Arkon Dark* y *Arkon Light*). Sus datos se guardan en su propia carpeta, separados de VS Code.
- **Sin telemetría.** Hereda de VSCodium la eliminación del rastreo de Microsoft.

![Diseño](docs/diseno-app.png)

![Iconos](docs/iconos.png)
![Temas](docs/tema.png)

## Cómo está hecho

Este repositorio no copia el código de VS Code. Guarda solo lo que hace diferente a Arkon y, al compilar:

1. Descarga VSCodium en la versión fijada en `upstream.json`. VSCodium, a su vez, descarga VS Code.
2. Le aplica la identidad de Arkon:
   - `branding/product.json`: nombre, identificadores y tienda de extensiones.
   - `branding/overlay/`: iconos, tema y textos.
   - `branding/patches/`: cambios pequeños al código de VS Code:
     - `arkon-01`: tema Arkon como predeterminado.
     - `arkon-02`: micrófono solo para el panel de Arkon y solo para audio.
     - `arkon-03`: chat a la derecha, visible y de 420 px desde el primer arranque.
     - `arkon-04`: subtítulo propio en la pantalla de bienvenida.
     - `arkon-05`: distribución tipo Zed. Chat a la izquierda y archivos a la derecha; sin barra de actividad ni buscador en el título; terminal sin GPU en Linux (evita parpadeos y bloqueos en máquinas virtuales); títulos de paneles en texto normal; sin minimapa; tipografía del editor a 14 px. Son valores de fábrica, así que se pueden cambiar en Ajustes.
   - whisper.cpp, compilado e incluido dentro de Arkon para el dictado local.
3. Integra la extensión Arkon desde su propio repositorio, con el chat en la barra derecha.
4. Compila con los scripts de VSCodium y crea los instaladores.

Así, actualizar a una nueva versión de VS Code consiste en cambiar un número y volver a compilar.

```
arkon-editor/
├── upstream.json              versión fijada de VSCodium y VS Code
├── branding/
│   ├── product.json           identidad del editor
│   ├── overlay/               iconos, temas y textos (misma estructura que VS Code)
│   └── patches/               parches propios
├── scripts/
│   ├── prepare.sh             descarga VSCodium y le aplica la identidad de Arkon
│   ├── build.sh               compila para el sistema actual
│   ├── package.sh             crea .dmg / .deb / .exe
│   ├── update-upstream.sh     actualiza a la última versión de VSCodium
│   ├── generate-icons.py      genera todos los iconos desde un solo diseño
│   └── generate-theme.py      genera los temas a partir de los oficiales de VS Code
└── .github/workflows/build.yml  compilación en la nube para macOS, Linux y Windows
```

## Compilar con GitHub Actions (recomendado)

Compilar VS Code tarda entre 1 y 2 horas por sistema y necesita una computadora potente. GitHub Actions lo hace en la nube para los 5 sistemas a la vez:

| Sistema | Arquitectura | Archivos |
| --- | --- | --- |
| macOS | Apple Silicon e Intel | `.dmg`, `.zip` |
| Windows | x64 y ARM64 | instalador `.exe`, `.zip` |
| Linux (Omarchy, Arch, Ubuntu, Fedora…) | x64 y ARM64 | `.tar.gz`, `.deb`, `.rpm` |

Windows de 32 bits no está disponible: VS Code y VSCodium dejaron de soportarlo.

1. Sube la extensión a un repositorio llamado `arkon` y este proyecto a otro llamado `arkon-editor`, los dos en tu cuenta.
2. En `arkon-editor`, abre **Actions › Compilar Arkon › Run workflow**.
3. Al terminar, descarga los instaladores desde la sección *Artifacts* de esa ejecución.
4. Para publicar una versión con todos los sistemas en *Releases*:

   ```bash
   gh workflow run build.yml -R A-L-Z/arkon-editor -f plataformas=todas -f version=0.2.0
   ```

   También puedes publicar creando una etiqueta:

   ```bash
   git tag v0.1.0 && git push origin v0.1.0
   ```

   Se compila todo y se crea un borrador en *Releases* con los instaladores.

**Recomendación:** haz público el repositorio `arkon-editor`. En repositorios públicos, GitHub Actions es gratis. En los privados, cada minuto de macOS cuenta como 10 de tu cuota mensual.

Si el repositorio de la extensión es privado, crea un token de solo lectura para ese repositorio y guárdalo como secret `ARKON_REPO_TOKEN`. Si la extensión tiene otro nombre, define la variable `ARKON_REPO` con `usuario/repositorio`.

## Instalar en Linux (Omarchy, Arch, Fedora, Ubuntu…)

**Instalar o actualizar con un solo comando** (necesitas `gh` con sesión iniciada):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/A-L-Z/arkon-editor/main/scripts/actualizar.sh)
```

Compila la última versión en GitHub para tu tipo de computadora, espera a que termine, la descarga y la instala.

**A mano:**

Descarga el `.tar.gz` que corresponde a tu computadora (`uname -m`: `aarch64` → arm64, `x86_64` → x64) e instálalo solo para tu usuario, sin sudo:

```bash
bash scripts/install-linux.sh ~/Downloads/Arkon-linux-arm64-*.tar.gz
```

En máquinas virtuales (como Omarchy en un Mac) el instalador abre Arkon sin aceleración gráfica, porque con ella la terminal parpadea y el editor se puede congelar. Para forzarlo: `ARKON_GPU=on` u `ARKON_GPU=off` antes del comando.

Aparece en el lanzador de aplicaciones como **Arkon** y se puede abrir con `arkon .`. Para quitarlo: `bash scripts/install-linux.sh --desinstalar`. En Ubuntu/Debian también puedes usar el `.deb`.

## Compilar en tu computadora

Necesitas:
- Node.js, en la versión de `work/vscodium/.nvmrc` (aparece después de `prepare.sh`),
- Python 3.11,
- `jq`, `git` y `cmake` (para compilar whisper.cpp),
- un compilador de C++: en macOS, `xcode-select --install`; en Linux, `build-essential libx11-dev libxkbfile-dev libsecret-1-dev libkrb5-dev fakeroot`,
- aproximadamente 16 GB de RAM y 30 GB libres en disco.

```bash
# con la extensión en ../arkon
bash scripts/build.sh
# los instaladores quedan en dist/
```

## Actualizar a una versión nueva de VS Code

```bash
bash scripts/update-upstream.sh   # fija la última versión de VSCodium, regenera los temas y comprueba los parches
```

Después compila con GitHub Actions y prueba antes de publicar. Si un parche deja de aplicar, el script lo indica.

## Limitaciones

- **Extensiones de Microsoft:** no se pueden instalar las propietarias, como C/C++, Pylance, Remote SSH, Live Share o Copilot. Sus licencias solo permiten usarlas en los productos de Microsoft. Casi todas tienen alternativas libres en Open VSX.
- **Sin firma de Apple ni de Windows:** macOS y Windows muestran un aviso la primera vez que abres la app. Las [notas de versión](docs/NOTAS-VERSION.md) explican cómo abrirla. Firmarla requiere una cuenta de desarrollador de Apple (99 USD al año) y un certificado de Windows.
- **Sin actualizaciones automáticas todavía:** las versiones nuevas se descargan desde *Releases*.

## Licencia

MIT. VS Code (Code - OSS) y VSCodium también son MIT.
