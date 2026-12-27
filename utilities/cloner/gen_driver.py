#!/usr/bin/env python3
"""Regenerate src/cloner_driver.ads from src/cloner_driver.py."""
from pathlib import Path
here = Path(__file__).resolve().parent
lines = (here / 'src/cloner_driver.py').read_text().split('\n')
if lines[-1] == '':
    lines = lines[:-1]
out = ['--  Generated from src/cloner_driver.py by gen_driver.py. Do not edit.',
       '', 'package Cloner_Driver is', '', '   Source : constant String :=']
for i, l in enumerate(lines):
    lit = '"' + l.replace('"', '""') + '"'
    out.append(('     ' if i == 0 else '     & ') + lit + ' & ASCII.LF')
out[-1] += ';'
out += ['', 'end Cloner_Driver;', '']
(here / 'src/cloner_driver.ads').write_text('\n'.join(out))
