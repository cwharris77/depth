"""Emit the tonal helmet mark from the front-facing Ravens SVG supplied as argv[1]."""
import re
import sys
import xml.etree.ElementTree as ET

paints = {'#000000': 'black', '#9e7c0c': 'ink', '#241773': 'ink',
          '#ffffff': 'charcoal', '#c60c30': 'red'}
print('export const DARKNESS_FACE = [')
for path in ET.parse(sys.argv[1]).getroot():
    assert path.get('transform') == 'matrix(.1,0,0,-.1,0,143.62)'
    tokens = re.findall(r'[A-Za-z]|-?[\d.]+', path.attrib['d'])
    points = []
    while tokens:
        if tokens[0].isalpha():
            cmd = tokens.pop(0)
        assert cmd in ('M', 'L', 'C')
        coords = []
        for _ in range(3 if cmd == 'C' else 1):
            x, y = float(tokens.pop(0)), float(tokens.pop(0))
            coords.append(f'{300 + x * .175:.2f},{381 - y * .175:.2f}')
        points.append(cmd + ' '.join(coords))
        if cmd == 'M':
            cmd = 'L'
    print(f"  {{ fill: '{paints[path.attrib['fill']]}', d: '{' '.join(points)}' }},")
print('] as const;')
