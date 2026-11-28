#!/usr/bin/env python3
"""Genera todos los iconos del editor Arkon a partir de un solo diseño.

Salida: branding/overlay/resources/... y branding/overlay/src/... con la misma estructura
que VSCodium (src/stable), que se copia encima del código de VS Code al compilar.

Requisitos: python3 con Pillow, rsvg-convert y ImageMagick (convert).
Uso: python3 scripts/generate-icons.py
"""
import io
import os
import subprocess
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'branding', 'overlay')
BG, FG, EDGE = '#141414', '#F2F2F2', '#2A2A2A'

# La "A" de Arkon en una cuadrícula de 256: dos trazos y un travesaño, sin colores.
GLYPH = '<path d="M64 196 128 64l64 132"/><path d="M94 152h68"/>'


def svg_full(size=256):
    """Cuadrado redondeado a sangre completa (Windows, Linux, servidor)."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 256 256">
  <rect width="256" height="256" rx="56" fill="{BG}"/>
  <rect x="1.5" y="1.5" width="253" height="253" rx="54.5" fill="none" stroke="{EDGE}" stroke-width="3"/>
  <g fill="none" stroke="{FG}" stroke-width="14" stroke-linejoin="round" stroke-linecap="round">{GLYPH}</g>
</svg>'''


def svg_macos():
    """Plantilla de iconos de macOS: 824/1024 con margen y sombra suave."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <filter id="s" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#000" flood-opacity="0.35"/>
    </filter>
  </defs>
  <rect x="100" y="100" width="824" height="824" rx="185" fill="{BG}" filter="url(#s)"/>
  <rect x="104" y="104" width="816" height="816" rx="181" fill="none" stroke="{EDGE}" stroke-width="8"/>
  <g transform="translate(100 100) scale(3.21875)" fill="none" stroke="{FG}" stroke-width="14" stroke-linejoin="round" stroke-linecap="round">{GLYPH}</g>
</svg>'''


def svg_glyph(color, opacity=1.0, size=40):
    """Solo la "A" (marca de agua del editor vacío)."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="40 40 176 176">
  <g fill="none" stroke="{color}" stroke-opacity="{opacity}" stroke-width="14" stroke-linejoin="round" stroke-linecap="round">{GLYPH}</g>
</svg>'''


def render(svg, w, h=None):
    png = subprocess.run(['rsvg-convert', '-w', str(w), '-h', str(h or w)], input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert('RGBA')


def out(*parts):
    p = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def font(size, bold=True):
    for f in ['/usr/share/fonts/opentype/inter/Inter-Bold.otf' if bold else '/usr/share/fonts/opentype/inter/Inter-Medium.otf',
              '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/System/Library/Fonts/Helvetica.ttc']:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def file_icon(label, size=512):
    """Icono de documento para asociaciones de archivo: hoja clara, esquina doblada y etiqueta del tipo."""
    s = size / 512
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1, fold = 96 * s, 40 * s, 416 * s, 472 * s, 96 * s
    page = [(x0, y0), (x1 - fold, y0), (x1, y0 + fold), (x1, y1), (x0, y1)]
    d.polygon(page, fill='#F4F4F4', outline='#BDBDBD')
    d.line([(x0, y0), (x1 - fold, y0), (x1, y0 + fold), (x1, y1), (x0, y1), (x0, y0)], fill='#BDBDBD', width=max(1, int(6 * s)))
    d.polygon([(x1 - fold, y0), (x1 - fold, y0 + fold), (x1, y0 + fold)], fill='#DADADA', outline='#BDBDBD')
    # Marca pequeña de Arkon
    mark = render(svg_full(), int(88 * s))
    im.alpha_composite(mark, (int(x0 + 28 * s), int(y0 + 28 * s)))
    if label:
        f = font(int((120 if len(label) <= 3 else 92) * s))
        tw = d.textlength(label, font=f)
        d.text(((size - tw) / 2, y1 - 190 * s), label, font=f, fill=BG)
    return im


LABELS = {
    'bat': 'BAT', 'bower': 'BWR', 'c': 'C', 'config': 'CFG', 'cpp': 'C++', 'csharp': 'C#', 'css': 'CSS', 'default': '',
    'go': 'GO', 'html': 'HTML', 'jade': 'PUG', 'java': 'JAVA', 'javascript': 'JS', 'json': 'JSON', 'less': 'LESS',
    'markdown': 'MD', 'php': 'PHP', 'powershell': 'PS1', 'python': 'PY', 'react': 'JSX', 'ruby': 'RB', 'sass': 'SASS',
    'shell': 'SH', 'sql': 'SQL', 'typescript': 'TS', 'vue': 'VUE', 'xml': 'XML', 'yaml': 'YML'
}
ICO_SIZES = [(256, 256), (128, 128), (96, 96), (64, 64), (48, 48), (32, 32), (24, 24), (20, 20), (16, 16)]


def main():
    full = svg_full()
    # Linux y servidor web
    render(full, 1024).save(out('resources', 'linux', 'code.png'))
    open(out('resources', 'linux', 'code.svg'), 'w').write(svg_full(1024))
    subprocess.run(['convert', out('resources', 'linux', 'code.png'), '-resize', '64x64', out('resources', 'linux', 'rpm', 'code.xpm')], check=True)
    render(full, 192).save(out('resources', 'server', 'code-192.png'))
    render(full, 512).save(out('resources', 'server', 'code-512.png'))
    render(full, 256).save(out('resources', 'server', 'favicon.ico'), sizes=ICO_SIZES)

    # macOS
    mac = render(svg_macos(), 1024)
    mac.save(out('resources', 'darwin', 'code.icns'))

    # Windows
    render(full, 256).save(out('resources', 'win32', 'code.ico'), sizes=ICO_SIZES)
    render(full, 70).save(out('resources', 'win32', 'code_70x70.png'))
    render(full, 150).save(out('resources', 'win32', 'code_150x150.png'))
    open(out('resources', 'win32', 'VisualElementsManifest.xml'), 'w').write('''<Application xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
	<VisualElements
		BackgroundColor="#141414"
		ShowNameOnSquare150x150Logo="on"
		Square150x150Logo="resources\\app\\resources\\win32\\code_150x150.png"
		Square70x70Logo="resources\\app\\resources\\win32\\code_70x70.png"
		ForegroundText="light"
		ShortDisplayName="Arkon" />
</Application>
''')
    # Imágenes del instalador (Inno Setup): banda lateral y logo pequeño, en todas las escalas
    for scale, big, small in [(100, (164, 314), (55, 55)), (125, (192, 386), (64, 68)), (150, (246, 459), (83, 80)),
                              (175, (273, 556), (92, 97)), (200, (328, 604), (110, 106)), (225, (355, 700), (119, 123)),
                              (250, (410, 797), (138, 140))]:
        b = Image.new('RGB', big, BG)
        logo = render(svg_glyph(FG, 1, 100), int(big[0] * 0.5))
        b.paste(logo, ((big[0] - logo.width) // 2, int(big[1] * 0.38) - logo.height // 2), logo)
        b.save(out('resources', 'win32', f'inno-big-{scale}.bmp'))
        sm = Image.new('RGB', small, '#FFFFFF')
        ic = render(full, int(min(small) * 0.86))
        sm.paste(ic, ((small[0] - ic.width) // 2, (small[1] - ic.height) // 2), ic)
        sm.save(out('resources', 'win32', f'inno-small-{scale}.bmp'))

    # Iconos de tipos de archivo
    for name, label in LABELS.items():
        im = file_icon(label)
        im.save(out('resources', 'darwin', f'{name}.icns'))
        im.save(out('resources', 'win32', f'{name}.ico'), sizes=ICO_SIZES)

    # Interfaz: logo de la barra de título y marca de agua del editor vacío
    open(out('src', 'vs', 'workbench', 'browser', 'media', 'code-icon.svg'), 'w').write(svg_full(1024))
    for theme, color, op in [('dark', '#B2B2B2', 0.3), ('light', '#B2B2B2', 0.35), ('hcDark', '#3C3C3C', 1), ('hcLight', '#B2B2B2', 1)]:
        open(out('src', 'vs', 'workbench', 'browser', 'parts', 'editor', 'media', f'letterpress-{theme}.svg'), 'w').write(svg_glyph(color, op))

    # Vista previa para revisar el resultado (no se incluye en el editor)
    prev = Image.new('RGB', (1400, 420), '#2b2b2b')
    prev.paste(mac.resize((360, 360)), (30, 30), mac.resize((360, 360)))
    x = 420
    for n in ['javascript', 'python', 'markdown', 'default']:
        im = file_icon(LABELS[n], 220)
        prev.paste(im, (x, 40), im); x += 230
    b = Image.open(out('resources', 'win32', 'inno-big-100.bmp'))
    prev.paste(b, (1220, 40))
    os.makedirs(os.path.join(ROOT, 'docs'), exist_ok=True)
    prev.save(os.path.join(ROOT, 'docs', 'iconos.png'))
    print('Iconos generados en', os.path.relpath(OUT, ROOT))


if __name__ == '__main__':
    main()
