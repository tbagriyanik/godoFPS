#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Tum ceviri anahtarlarinda tr/en yer tutucu sayisini karsilastirir.
%% kacisli literal yuzde sayilmaz.
"""
import re
import sys

PLACEHOLDER = re.compile(r'%(?:%|(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?[sdif])')
KEY_RE = re.compile(r'"([A-Za-z0-9_.]+)":\s*\{"tr":\s*"((?:[^"\\]|\\.)*)",\s*"en":\s*"((?:[^"\\]|\\.)*)"\}')

src = open('scripts/LanguageManager.gd', encoding='utf-8').read()
bad = 0
total = 0
for m in KEY_RE.finditer(src):
    total += 1
    tr = [p for p in PLACEHOLDER.findall(m.group(2)) if p != '%%']
    en = [p for p in PLACEHOLDER.findall(m.group(3)) if p != '%%']
    if len(tr) != len(en):
        bad += 1
        print(f"MISMATCH {m.group(1)}: tr={tr} en={en}")
print(f"anahtar: {total}, uyumsuz: {bad}")
sys.exit(1 if bad else 0)
