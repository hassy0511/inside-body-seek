#!/usr/bin/env python3
"""読みこみの 画面（boot splash）の 絵を 作る。

ブラウザ版は ゲームが 届く まで（約 90 MB）この 絵を 出す。前は Godot の 黒い 画面だった。
題は タイトル画面と 同じ 絵（title_logo。発注 W4-01 の 順 3）を 同じ 位置・大きさに 置いて、読みこみから タイトルへ
そのまま つながる ように する（ロゴの 絵が 無ければ 前の とおり 字で 描く）。下の ひとことも タイトルと 同じ 白い 字に こい ふち。
絵は すきとおった 地に 描く：まわりの 色は project.godot の boot_splash/bg_color（タイトルの 上の ピンク）。

  使い方: <PIL の 入った python> tools/make_boot_splash.py            # godot/assets/boot_splash.png を 作る
  船の 絵は godot/assets/ui/ship_three_quarter.png（発注 W4-03 の 絵）。タイトルの ロゴ・字の 位置を 動かしたら 作りなおす。
  タイトルの 背景の 絵（title_keyvisual）は 使わない：1280×720 の 絵は 1 MB を こえ、おそい 回線で 読みこみの 画面が おくれる。
  下の 4 分の 1 は あけて おく：ブラウザ版は そこ（下から 10 ％）に 読みこみの 棒を 出す。
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, "godot/assets/fonts/MPLUSRounded1c-Bold.ttf")
SHIP = os.path.join(ROOT, "godot/assets/ui/ship_three_quarter.png")
LOGO = os.path.join(ROOT, "godot/assets/ui/title_logo.png")
OUT = os.path.join(ROOT, "godot/assets/boot_splash.png")

W, H = 1280, 720
INK = (69, 41, 56, 255)          # ui_theme.gd の INK
PINK = (230, 89, 128, 255)       # title.gd の「だいぼうけん」
SUB = (115, 89, 102, 255)        # title.gd の 小さい 文
# タイトル画面で はかった 字の まん中の 高さ（1280×720）
TITLE_Y = (150, 270)
SUB_Y = 357
# ロゴの 絵が ある とき：タイトル画面で はかった ロゴの 箱（title.gd の art_rect 520×228 が 置かれる 所）と ひとことの まん中
LOGO_BOX = (380, 100, 520, 228)
SUB_Y_LOGO = 362
SUB_EDGE = (77, 38, 64, 255)     # title.gd の ひとことの ふち（絵の 上で 読める ように 白い 字に こい ふち）
SHIP_H = 190                     # 船の 高さ（字に かからない 大きさに 縮める）
SHIP_Y = 474                     # 船の まん中
LOAD_Y = 598                     # 「よみこみちゅう…」の まん中（読みこみの 棒は 632〜648）
# あわ（タイトルと 同じ 白い 丸。位置は 決めうち：x, y, 半径）
BUBBLES = [(58, 170, 24), (174, 338, 34), (238, 410, 30), (1040, 166, 32), (982, 108, 22),
           (1120, 198, 26), (1258, 160, 28), (618, 26, 17), (756, 32, 16), (294, 494, 21),
           (1082, 238, 26), (358, 606, 20)]


def centered(draw, text, y, font, fill):
    box = draw.textbbox((0, 0), text, font=font)
    x = (W - (box[2] - box[0])) / 2 - box[0]
    draw.text((x, y - (box[1] + box[3]) / 2), text, font=font, fill=fill)


def main() -> int:
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # あわ：うすい 白の 丸と 白い ふち（4 倍で 描いて 縮める：ふちを なめらかに）
    big = Image.new("RGBA", (W * 4, H * 4), (0, 0, 0, 0))
    bd = ImageDraw.Draw(big)
    for x, y, r in BUBBLES:
        bd.ellipse([(x - r) * 4, (y - r) * 4, (x + r) * 4, (y + r) * 4],
                   fill=(255, 255, 255, 89), outline=(255, 255, 255, 153), width=8)
    im.alpha_composite(big.resize((W, H), Image.LANCZOS))
    d = ImageDraw.Draw(im)
    sub_font = ImageFont.truetype(FONT, 24)
    sub_text = "ちいさくなって からだのなかを たんけんしよう！"
    if os.path.exists(LOGO):
        logo = Image.open(LOGO).convert("RGBA")
        x, y, bw, bh = LOGO_BOX
        k = min(bw / logo.width, bh / logo.height)
        logo = logo.resize((round(logo.width * k), round(logo.height * k)), Image.LANCZOS)
        im.alpha_composite(logo, (x + (bw - logo.width) // 2, y + (bh - logo.height) // 2))
        box = d.textbbox((0, 0), sub_text, font=sub_font)
        sx = (W - (box[2] - box[0])) / 2 - box[0]
        d.text((sx, SUB_Y_LOGO - (box[1] + box[3]) / 2), sub_text, font=sub_font, fill=(255, 255, 255, 255),
               stroke_width=4, stroke_fill=SUB_EDGE)
    else:
        title = ImageFont.truetype(FONT, 72)
        centered(d, "からだのなか", TITLE_Y[0], title, INK)
        centered(d, "だいぼうけん", TITLE_Y[1], title, PINK)
        centered(d, sub_text, SUB_Y, sub_font, SUB)
    ship = Image.open(SHIP).convert("RGBA")
    ship = ship.resize((round(ship.width * SHIP_H / ship.height), SHIP_H), Image.LANCZOS)
    im.alpha_composite(ship, ((W - ship.width) // 2, SHIP_Y - ship.height // 2))
    centered(d, "よみこみちゅう…", LOAD_Y, ImageFont.truetype(FONT, 28), SUB)
    im.save(OUT)
    print("wrote", OUT, im.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
