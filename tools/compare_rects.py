#!/usr/bin/env python3
"""ボタン・パネルの 四角が 動いて いないかを くらべる。

  使い方: python3 tools/compare_rects.py <前の フォルダ> <後の フォルダ>
  フォルダは `tools/screenshot.sh "<なにを>" <フォルダ>/ --rects` が 書いた *.rects.txt を ならべた もの。
  画面ごとに、種類と 文字が 同じ いちばん 近い 四角の 位置と 大きさの ちがいの 最大を 出す。数や 種類が ちがえば そう 書く。
"""
import glob
import os
import sys


def load(path):
    rows = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line:
                continue
            cls, label, x, y, w, h = line.split("\t")
            rows.append((cls, label, float(x), float(y), float(w), float(h)))
    return rows


def main():
    a_dir, b_dir = sys.argv[1], sys.argv[2]
    worst = (0.0, "")
    bad = False
    for a in sorted(glob.glob(os.path.join(a_dir, "*.rects.txt"))):
        name = os.path.basename(a)
        b = os.path.join(b_dir, name)
        if not os.path.exists(b):
            print(f"{name}: 後が 無い")
            bad = True
            continue
        ra, rb = load(a), load(b)
        # 種類と 文字が 同じ もので、いちばん 近い 四角を 対に する（後で 足した 箱は「新しい」と 書く）
        used = set()
        pairs = []
        for r in ra:
            cand = [(max(abs(r[i] - q[i]) for i in range(2, 6)), j) for j, q in enumerate(rb) if j not in used and q[:2] == r[:2]]
            if not cand:
                print(f"{name}: 後に 無い {r}")
                bad = True
                continue
            d, j = min(cand)
            used.add(j)
            pairs.append((r, rb[j]))
        for j, q in enumerate(rb):
            if j not in used:
                print(f"{name}: 新しい {q}")
        m, where = 0.0, ""
        for p, q in pairs:
            d = max(abs(p[i] - q[i]) for i in range(2, 6))
            if d > m:
                m, where = d, f"{p[0]} {p[1]!r} 前 {p[2:]} 後 {q[2:]}"
        print(f"{name}: {len(pairs)} 組、最大の ちがい {m:.1f} px" + (f"（{where}）" if m > 0 else ""))
        if m > worst[0]:
            worst = (m, f"{name} {where}")
        if m > 1.0:
            bad = True
    print(f"いちばん 大きい ちがい: {worst[0]:.1f} px {worst[1]}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
