"""Exports the character pixel icons to assets/icons/<id>.png (24x24).
Real characters come from draw.py; every character file marked
placeholder = true gets the grey stand-in with its jersey number.
Run from the repo root: python tools/icons/export.py"""
import glob, os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
from draw import REAL, placeholder
root = os.path.join(os.path.dirname(__file__), '..', '..')
out = os.path.join(root, 'assets', 'icons')
os.makedirs(out, exist_ok=True)
n = 0
for key, fn in REAL.items():
    fn().save(os.path.join(out, f'{key}.png')); n += 1
for path in sorted(glob.glob(os.path.join(root, 'data', 'characters', '*.tres'))):
    text = open(path, encoding='utf-8-sig').read()
    cid = re.search(r'^id = &"(\w+)"', text, re.M).group(1)
    if cid in REAL or not re.search(r'^placeholder = true', text, re.M):
        continue
    num = re.search(r'^number = (\d+)', text, re.M)
    placeholder(int(num.group(1)) if num else None).save(os.path.join(out, f'{cid}.png')); n += 1
print('exported', n, 'icons to', os.path.normpath(out))
