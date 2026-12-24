#!/usr/bin/env python3
"""Lists every text of the game with its file and line (for the skill yazi-duzelt).

python3 tools/yazilar.py [--isaretli] [file.gd ...]
--isaretli: only those that match a pattern worth a second look.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORD = r"[a-zçğıöşüâîû]+"
SIGNS = [
    ("x değil, y", re.compile(r"\bdeğil(di|dir)?[,;:]|\bdeğil[,.]? (ama|aynı zamanda)", re.I)),
    ("büyütme", re.compile(r"\b(eşsiz|büyüleyici|muhteşem|kadim|gizemli|sonsuz|olağanüstü|benzersiz|adeta|önemli bir|dönüm noktası|inanılmaz|mükemmel)", re.I)),
    ("hazır laf", re.compile(r"tebrikler|hazır mısın|macera|seni bekliyor|keşfet|tadını çıkar|unutma[:,!.]", re.I)),
    ("üçleme", re.compile(rf"\b{WORD}, {WORD}(,)? ve {WORD}\b", re.I)),
    ("tire", re.compile(r"[–—]| - ")),
    ("ünlem", re.compile(r"!")),
    ("edilgen", re.compile(r"(mektedir|maktadır|ılmalıdır|ilmelidir|abilmektedir|ebilmektedir|bulunmamaktadır)", re.I)),
    ("sahneleme", re.compile(r"\b(asıl mesele|işin aslı|şöyle düşün|kısacası|sonuç olarak|bir bakıma)", re.I)),
    ("boş bağ", re.compile(r"\b(sayesinde|böylece|bir parçası olarak|ile bağlantılı|anlamına gel)", re.I)),
]
TEXT = re.compile(r'"((?:[^"\\]|\\.)*)"')


def texts(path):
    for number, line in enumerate(open(path, encoding="utf-8"), 1):
        code = line.lstrip()
        if code.startswith("#") or "push_error(" in line or "printerr(" in line:
            continue
        for m in TEXT.finditer(line):
            t = m.group(1)
            if "://" in t or line[: m.start()].count("\t#"):
                continue
            if re.search(r"[çğıöşüÇĞİÖŞÜ]", t) or re.search(r"[A-Za-z]{2,} [A-Za-z]{2,}", t) or re.match(r"^[A-Z][a-z]{2,}[.!?]?$", t):
                yield number, t


def main():
    args = sys.argv[1:]
    marked = "--isaretli" in args
    only = [a for a in args if not a.startswith("--")]
    for folder in ("scripts/game", "scripts/ui", "scripts/station"):
        for path in sorted(glob.glob(os.path.join(ROOT, folder, "*.gd"))):
            if only and os.path.basename(path) not in only:
                continue
            shown = []
            for number, t in texts(path):
                signs = [n for n, rx in SIGNS if rx.search(t)]
                if signs or not marked:
                    shown.append(f"{number}: {t}" + (f"   <{', '.join(signs)}>" if signs else ""))
            if shown:
                print(f"== {os.path.relpath(path, ROOT)}")
                print("\n".join(shown))


main()
