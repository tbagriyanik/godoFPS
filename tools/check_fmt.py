#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""_tr("key") % args icin: ceviri yer tutucu sayisi ile verilen arguman sayisini karsilastirir.
Tek hatayi raporlar: "not all arguments converted during string formatting in operator '%'".
"""
import re
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LM = os.path.join(ROOT, 'scripts', 'LanguageManager.gd')

# %% is an escaped literal percent, not a placeholder.
PLACEHOLDER = re.compile(r'%(?:%|(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?[sdif])')
KEY_RE = re.compile(r'"([A-Za-z0-9_.]+)":\s*\{"tr":\s*"((?:[^"\\]|\\.)*)",\s*"en":\s*"((?:[^"\\]|\\.)*)"\}')
CALL_RE = re.compile(r'_tr\("([^"]+)"\)\s*%\s*')


def split_args(arg_text):
    """'[a, f(b, c), d]' -> 3 ; 'x' -> 1. Ic ice parantez duyarlı."""
    if not arg_text.startswith('['):
        return 1
    depth = 0
    count = 0
    seen = False
    for ch in arg_text:
        if ch in '([{':
            depth += 1
            if ch == '[':
                seen = True
        elif ch in ')]}':
            depth -= 1
            if ch == ']' and depth == 0:
                break
        elif ch == ',' and depth == 1:
            count += 1
    if seen:
        return count + 1 if arg_text.strip() != '[]' else 0
    return 1


def count_placeholders(text):
    """%% kaçışlı literal yüzde işareti sayılmaz."""
    return sum(1 for m in PLACEHOLDER.finditer(text) if m.group(0) != '%%')


def main():
    src = open(LM, encoding='utf-8').read()
    keys = {}
    for m in KEY_RE.finditer(src):
        keys[m.group(1)] = (count_placeholders(m.group(2)),
                            count_placeholders(m.group(3)))

    problems = []
    for path in glob.glob(os.path.join(ROOT, 'scripts', '**', '*.gd'), recursive=True):
        rel = os.path.relpath(path, ROOT)
        lines = open(path, encoding='utf-8').read().split('\n')
        for i, line in enumerate(lines, 1):
            for m in CALL_RE.finditer(line):
                key = m.group(1)
                if key not in keys:
                    problems.append((rel, i, key, 'ANAHTAR YOK'))
                    continue
                # arguman metni: satir icinde, % den sonrasi
                tail = line[m.end():]
                # denge takibi ile tek ifadeyi al
                depth = 0
                out = ''
                started = False
                for ch in tail:
                    if ch in '([{':
                        depth += 1
                        started = True
                    elif ch in ')]}':
                        depth -= 1
                        if depth == 0:
                            out += ch
                            break
                    if started or depth > 0:
                        out += ch
                    if depth == 0 and not started and ch.strip():
                        started = True
                        out += ch
                n = split_args(out.strip())
                tr, en = keys[key]
                if n != tr or n != en:
                    problems.append((rel, i, key, f'args={n} tr={tr} en={en}'))

    for p in problems:
        print(p)
    print(f'toplam sorun: {len(problems)}')
    return len(problems)


if __name__ == '__main__':
    sys.exit(1 if main() else 0)
