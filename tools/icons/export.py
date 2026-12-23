"""Exports the character pixel icons in draw.py to assets/icons/<id>.png (24x24).
Stops if an icon doesn't fit inside the round plates of the fielding screen,
and lists any character that has no icon yet.
Run from the repo root: python tools/icons/export.py"""
import glob, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw import ICONS, outside
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
out = os.path.join(root, 'assets', 'icons')
os.makedirs(out, exist_ok=True)
icons = {key: fn() for key, fn in ICONS.items()}
bad = {key: outside(im) for key, im in icons.items() if outside(im)}
if bad:
    sys.exit('\n'.join(f'{key} pokes out of the circle at {spots}' for key, spots in bad.items()))
for key, im in icons.items():
    im.save(os.path.join(out, f'{key}.png'))
print('exported', len(icons), 'icons to', os.path.normpath(out))
ids = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(root, 'data', 'characters', '*.tres'))}
missing = sorted(ids - set(icons))
if missing:
    print('no icon yet:', ', '.join(missing))
