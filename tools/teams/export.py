"""Writes assets/teams/<short>.png for every logo in draw.py and draw_more.py: python tools/teams/export.py"""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from draw import LOGOS
from draw_more import LOGOS as MORE
out = os.path.join(here, '..', '..', 'assets', 'teams')
os.makedirs(out, exist_ok=True)
for k, fn in {**LOGOS, **MORE}.items():
    fn().save(os.path.join(out, k + '.png'))
    print(k)
