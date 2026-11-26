#!/usr/bin/env python3
"""Reflow the existing flyer and impose three 97 × 194 mm copies on A4."""

from build_flyer import (
    ASSETS, DEST, GOLD, INK, MARKETING, SOURCE, V2, app_phone, box, brand,
    embedded, picture, render_png, text, vector,
)


def front():
    return ''.join([
        '<defs><linearGradient id="top" x2="100%" y2="100%">'
        '<stop stop-color="#093325"/><stop offset="1" stop-color="#0d6543"/>'
        '</linearGradient><clipPath id="hero-narrow">'
        + box(0, 306, 485, 440, 'white') + '</clipPath></defs>',
        box(0, 0, 485, 970, 'url(#top)'),
        brand(24, 29, 56, 'white'),
        box(25, 104, 201, 28, '#1b7252', 14),
        text('YETKAZIB BERISH MAVJUD', 36, 123, 12.7, 'white', True, .55),
        text('Do‘kon o‘zi', 23, 183, 51, 'white', True, -1.8),
        text('uyingizga keladi!', 23, 236, 51, GOLD, True, -1.8),
        text('Besh Kashtan ilovasi ishga tushdi.', 25, 267, 19, 'white', True),
        text('Tanlang — manzilingizga yetkazib beramiz.', 25, 291, 17, '#e5f5e9'),
        '<image x="0" y="306" width="485" height="440" '
        'clip-path="url(#hero-narrow)" preserveAspectRatio="xMaxYMid slice" '
        f'xlink:href="{embedded(SOURCE / "hero.png")}"/>',
        '<g transform="translate(-14 56) scale(.72)">' + app_phone() + '</g>',
        box(0, 746, 485, 224, '#fffaf0'),
        box(0, 743, 485, 4, GOLD),
        box(24, 779, 142, 142, '#ffffff', 10, '#dbe4da'),
        vector(V2 / 'besh-kashtan-app-qr.svg', 28, 783, 134, 134, crisp=True),
        text('Ilovani yuklab oling', 182, 788, 25, INK, True, -.4),
        text('QR kodni telefon kamerasi', 183, 812, 15.8, '#365948'),
        text('bilan skanerlang.', 183, 832, 15.8, '#365948'),
        vector(SOURCE / 'app-store.svg', 183, 842, 153, 51),
        picture(SOURCE / 'google-play.png', 166, 891, 198, 76),
    ])


def store_row(y, title, description, photo):
    return ''.join([
        box(24, y, 437, 54, '#ffffff', 10, '#dce6dd'),
        picture(photo, 30, y + 5, 74, 44, 6, cover=True),
        text(title, 118, y + 23, 18, INK, True, -.2),
        text(description, 118, y + 42, 14.5, '#415e52'),
    ])


def step(index, y, title, description):
    return ''.join([
        box(25, y, 34, 34, GOLD, 9),
        text(str(index), 36, y + 24, 18, INK, True),
        text(title, 70, y + 15, 17.5, INK, True),
        text(description, 70, y + 38, 15, '#324f43'),
    ])


def back():
    stores = ASSETS / 'stores'
    shop_rows = (
        ('1005 Xozmak', 'Xo‘jalik mollari', ASSETS / 'categories/household/tools.webp'),
        ('Oziq-ovqat', 'Kundalik mahsulotlar', stores / 'grocery.webp'),
        ('Go‘sht do‘koni', 'Go‘sht mahsulotlari', ASSETS / 'products/meat/beef-meat.webp'),
        ('Pokiza Halol', 'Shashlik va marinovka', stores / 'shashlik.webp'),
        ('Ofiyat', 'Milliy taomlar', MARKETING / 'ofiyat-app-2026-11/ofiyat-food-hero.png'),
    )
    steps = (
        ('Ilovani yuklab oling', 'QR kodni skanerlang yoki ilovani qidiring.'),
        ('Mahsulotlarni savatga qo‘shing', 'Do‘konni oching va kerakli mahsulotlarni tanlang.'),
        ('Telefon raqamingizni tasdiqlang', 'Yetkazish manzilini xaritada belgilang.'),
        ('Buyurtmani tasdiqlang', 'Buyurtma holatini ilovada kuzating.'),
    )
    return ''.join([
        box(0, 0, 485, 970, '#f7faf5'),
        box(0, 0, 485, 88, '#0b4532'),
        brand(24, 24, 44, 'white'),
        text('XARID QO‘LLANMASI', 279, 52, 12.5, '#dcf2e4', True, .7),
        text('Bir ilovada nimalar bor?', 24, 128, 28, INK, True, -.55),
        *(store_row(145 + i * 61, *row) for i, row in enumerate(shop_rows)),
        '<path d="M24 462H461" stroke="#d4e3d8"/>',
        text('Qanday buyurtma beriladi?', 24, 503, 28, INK, True, -.55),
        '<path d="M42 538V705" stroke="#e0d9b8" stroke-width="2"/>',
        *(step(i + 1, 521 + i * 55, *row) for i, row in enumerate(steps)),
        box(24, 752, 437, 131, '#0b4532', 15),
        text('Ilovani nomi bo‘yicha qidiring', 41, 786, 21, 'white', True, -.2),
        text('GOOGLE PLAY', 41, 817, 13, '#b5e6ca', True, .65),
        text('APP STORE', 261, 817, 13, '#b5e6ca', True, .65),
        text('Kashtan Market', 41, 849, 20, 'white', True),
        text('Besh Kashtan', 261, 849, 20, 'white', True),
        '<path d="M241 803V856" stroke="#387760"/>',
        text('Mahsulotlar va yetkazib berish imkoniyati', 24, 916, 14.7, '#486155'),
        text('manzilingizga bog‘liq.', 24, 937, 14.7, '#486155'),
    ])


def sheet(content):
    # A4 landscape, in millimetres. Each repeated panel uses 5 units per mm.
    # Identical panels and cut marks align after a short-edge duplex flip.
    starts = (3, 100, 197)
    cuts = (*starts, 294)
    ticks = ''.join(f'M{x} 3V7.5 M{x} 202.5V207 ' for x in cuts)
    ticks += ''.join(f'M0.8 {y}H2.5 M294.5 {y}H296.2 ' for y in (8, 202))
    return ''.join([
        box(0, 0, 297, 210, 'white'),
        f'<defs><g id="panel">{content}</g></defs>',
        *(f'<use transform="translate({x} 8) scale(.2)" xlink:href="#panel"/>' for x in starts),
        f'<path d="{ticks}" fill="none" stroke="#28322e" stroke-width=".16"/>',
    ])


if __name__ == '__main__':
    for side, layout in (('old', front), ('orqa', back)):
        render_png(DEST / f'besh-kashtan-a4-3x-{side}.png', sheet(layout()),
                   3508, 2480, '0 0 297 210')
