#!/usr/bin/env python3
"""Genera los temas monocromos "Arkon Dark" y "Arkon Light" a partir de los temas oficiales de VS Code.

- La interfaz queda en escala de grises; los botones y acentos usan blanco/negro en lugar de azul.
- Los colores que dan información (errores, avisos, git, diferencias, terminal) conservan su tono, atenuado.
- La sintaxis conserva un tinte muy suave para que el código siga siendo legible.

Uso: python3 scripts/generate-theme.py <ruta-al-código-de-vscode>
(ejecútalo cuando subas de versión de VS Code; el resultado se guarda en el repositorio)
"""
import colorsys
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'branding', 'overlay', 'extensions', 'theme-arkon')


def jsonc(text):
    """JSON con comentarios y comas finales → JSON."""
    out, i, n, in_str = [], 0, len(text), False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if c == '\\':
                out.append(text[i + 1]); i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True; out.append(c)
        elif text.startswith('//', i):
            while i < n and text[i] != '\n':
                i += 1
            continue
        elif text.startswith('/*', i):
            i = text.index('*/', i) + 2
            continue
        else:
            out.append(c)
        i += 1
    return json.loads(re.sub(r',(\s*[}\]])', r'\1', ''.join(out)))


SEMANTIC = re.compile(r'error|warning|info|git|diff|merge|conflict|testing|ansi|debug|added|deleted|modified|'
                      r'renamed|untracked|ignored|problems|charts|inputValidation|minimapGutter|editorGutter|'
                      r'notificationsErrorIcon|notificationsWarningIcon|notificationsInfoIcon|scm|stage|'
                      r'bracketHighlightingForeground|editorBracketPairGuide|terminalCommandDecoration', re.I)


def parse(c):
    c = c.lstrip('#')
    if len(c) in (3, 4):
        c = ''.join(ch * 2 for ch in c)
    r, g, b = (int(c[k:k + 2], 16) / 255 for k in (0, 2, 4))
    a = c[6:8] if len(c) == 8 else ''
    return r, g, b, a


def fmt(r, g, b, a=''):
    return '#%02X%02X%02X%s' % (round(r * 255), round(g * 255), round(b * 255), a.upper())


def scale_sat(color, factor):
    if not isinstance(color, str) or not color.startswith('#'):
        return color
    r, g, b, a = parse(color)
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return fmt(*colorsys.hls_to_rgb(h, l, s * factor), a)


def gray(color):
    if not isinstance(color, str) or not color.startswith('#'):
        return color
    r, g, b, a = parse(color)
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b  # luminancia percibida
    return fmt(y, y, y, a)


ACCENTS = {
    'dark': {
        'focusBorder': '#8A8A8A', 'button.background': '#E8E8E8', 'button.foreground': '#141414',
        'button.hoverBackground': '#FFFFFF', 'activityBar.activeBorder': '#F2F2F2', 'activityBarBadge.background': '#E8E8E8',
        'activityBarBadge.foreground': '#141414', 'badge.background': '#3A3A3A', 'badge.foreground': '#F2F2F2',
        'progressBar.background': '#BDBDBD', 'textLink.foreground': '#E0E0E0', 'textLink.activeForeground': '#FFFFFF',
        'tab.activeBorderTop': '#F2F2F2', 'panelTitle.activeBorder': '#F2F2F2', 'statusBarItem.remoteBackground': '#2A2A2A',
        'statusBarItem.remoteForeground': '#E8E8E8', 'editorCursor.foreground': '#F2F2F2', 'checkbox.selectBackground': '#E8E8E8'
    },
    'light': {
        'focusBorder': '#6B6B6B', 'button.background': '#1A1A1A', 'button.foreground': '#FFFFFF',
        'button.hoverBackground': '#000000', 'activityBar.activeBorder': '#1A1A1A', 'activityBarBadge.background': '#1A1A1A',
        'activityBarBadge.foreground': '#FFFFFF', 'badge.background': '#E0E0E0', 'badge.foreground': '#1A1A1A',
        'progressBar.background': '#4A4A4A', 'textLink.foreground': '#1A1A1A', 'textLink.activeForeground': '#000000',
        'tab.activeBorderTop': '#1A1A1A', 'panelTitle.activeBorder': '#1A1A1A', 'statusBarItem.remoteBackground': '#E6E6E6',
        'statusBarItem.remoteForeground': '#1A1A1A', 'editorCursor.foreground': '#1A1A1A', 'checkbox.selectBackground': '#1A1A1A'
    }
}


def convert(src, kind, name):
    t = jsonc(open(src, encoding='utf8').read())
    colors = {}
    for k, v in (t.get('colors') or {}).items():
        colors[k] = scale_sat(v, 0.55) if SEMANTIC.search(k) else gray(v)
    colors.update(ACCENTS[kind])
    tokens = []
    for rule in t.get('tokenColors') or []:
        r = json.loads(json.dumps(rule))
        st = r.get('settings', {})
        for key in ('foreground', 'background'):
            if key in st:
                st[key] = scale_sat(st[key], 0.32)
        tokens.append(r)
    semantic = {}
    for k, v in (t.get('semanticTokenColors') or {}).items():
        if isinstance(v, str):
            semantic[k] = scale_sat(v, 0.32)
        elif isinstance(v, dict):
            semantic[k] = {kk: (scale_sat(vv, 0.32) if kk == 'foreground' else vv) for kk, vv in v.items()}
    return {
        '$schema': 'vscode://schemas/color-theme', 'name': name, 'type': kind,
        'semanticHighlighting': t.get('semanticHighlighting', True),
        'colors': dict(sorted(colors.items())), 'tokenColors': tokens, 'semanticTokenColors': semantic
    }


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    themes = os.path.join(sys.argv[1], 'extensions', 'theme-defaults', 'themes')
    os.makedirs(os.path.join(OUT, 'themes'), exist_ok=True)
    for kind, src in (('dark', '2026-dark.json'), ('light', '2026-light.json')):
        name = 'Arkon ' + kind.capitalize()
        data = convert(os.path.join(themes, src), kind, name)
        if any('include' in str(k) for k in data):
            raise SystemExit('El tema base usa "include": revisa el script.')
        json.dump(data, open(os.path.join(OUT, 'themes', f'arkon-{kind}.json'), 'w'), indent='\t')
    pkg = {
        'name': 'theme-arkon', 'displayName': 'Temas de Arkon', 'description': 'Temas monocromos de Arkon',
        'version': '1.0.0', 'publisher': 'vscode', 'license': 'MIT', 'engines': {'vscode': '*'}, 'categories': ['Themes'],
        'contributes': {'themes': [
            {'id': 'Arkon Dark', 'label': 'Arkon Dark', 'uiTheme': 'vs-dark', 'path': './themes/arkon-dark.json'},
            {'id': 'Arkon Light', 'label': 'Arkon Light', 'uiTheme': 'vs', 'path': './themes/arkon-light.json'}
        ]}
    }
    json.dump(pkg, open(os.path.join(OUT, 'package.json'), 'w'), indent=2, ensure_ascii=False)
    print('Temas generados en', os.path.relpath(OUT, ROOT))


if __name__ == '__main__':
    main()
