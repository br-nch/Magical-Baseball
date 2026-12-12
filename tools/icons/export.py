"""Exports the character pixel icons to assets/icons/<id>.png (32x32).
Run from the repo root: python tools/icons/export.py"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from draw import REAL, placeholder
out = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'icons')
os.makedirs(out, exist_ok=True)
for key, fn in REAL.items():
    fn().save(os.path.join(out, f'{key}.png'))
placeholder(0).save(os.path.join(out, '_standin.png'))
print('exported', len(REAL) + 1, 'icons to', os.path.normpath(out))
