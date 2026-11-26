#!/usr/bin/env python3
"""Render the two native SVG layouts to bleed-inclusive RGB PNGs."""

import base64
import html
import io
import struct
import zlib
from functools import cache
from pathlib import Path
from xml.etree import ElementTree as ET

import cairo
import gi

gi.require_version('Rsvg', '2.0')
gi.require_version('GdkPixbuf', '2.0')
from gi.repository import GdkPixbuf, Gio, Rsvg


SOURCE = Path(__file__).resolve().parent
DEST = SOURCE.parent
MARKETING = DEST.parent
APP = MARKETING.parent.parent
ASSETS = APP / 'assets'
V2 = MARKETING / 'delivery-launch-v2-2026-11'
WIDTH, HEIGHT = 1819, 2551
INK, GOLD = '#082b21', '#ffdb63'


@cache
def embedded(path):
    if path.suffix == '.webp':
        pixbuf = GdkPixbuf.Pixbuf.new_from_file(str(path))
        ok, data = pixbuf.save_to_bufferv('png', [], [])
        if not ok:
            raise ValueError(path)
        mime = 'image/png'
    else:
        data = path.read_bytes()
        mime = 'image/jpeg' if path.suffix == '.jpg' else 'image/png'
    return f'data:{mime};base64,' + base64.b64encode(data).decode('ascii')


def box(x, y, w, h, fill, radius=0, stroke='none'):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" '
            f'fill="{fill}" stroke="{stroke}"/>')


def text(s, x, y, size, fill=INK, bold=False, spacing=0):
    return (f'<text x="{x}" y="{y}" font-size="{size}" fill="{fill}" '
            f'font-weight="{700 if bold else 400}" letter-spacing="{spacing}">'
            f'{html.escape(s)}</text>')


def picture(path, x, y, w, h, radius=0, cover=False):
    mode = 'slice' if cover else 'meet'
    image = (f'<image x="{x}" y="{y}" width="{w}" height="{h}" '
             f'preserveAspectRatio="xMidYMid {mode}" '
             f'xlink:href="{embedded(path)}"/>')
    if not (radius or cover):
        return image
    key = f'c{x}_{y}_{w}_{h}'
    return (f'<defs><clipPath id="{key}">{box(x, y, w, h, "white", radius)}'
            f'</clipPath></defs><g clip-path="url(#{key})">{image}</g>')


def vector(path, x, y, w, h, *, crisp=False):
    artwork = ET.parse(path).getroot()
    for key, value in {'x': x, 'y': y, 'width': w, 'height': h}.items():
        artwork.set(key, str(value))
    if crisp:
        artwork.set('shape-rendering', 'crispEdges')
    return ET.tostring(artwork, encoding='unicode')


def brand(x, y, size, color):
    return (
        box(x, y, size, size, '#ffffff', 14)
        + picture(V2 / 'app-logo.png', x + 4, y + 4, size - 8, size - 8)
        + text('Besh Kashtan', x + size + 14, y + size * .70, size * .48, color, True)
    )


def app_phone():
    # Use the public store listing screenshot, framing the catalog area
    # without the OS status bar or the partially visible video feed.
    return ''.join([
        box(56, 418, 201, 411, '#071b14', 25, '#5b7668'),
        box(64, 428, 185, 391, '#f5f6f8', 18),
        '<defs><clipPath id="phone-screen">'
        + box(64, 428, 185, 391, 'white', 18) + '</clipPath></defs>',
        '<g clip-path="url(#phone-screen)">',
        '<svg x="64" y="441" width="185" height="335" viewBox="0 76 780 1412">',
        picture(SOURCE / 'app-home.jpg', 0, 0, 780, 1733),
        '</svg></g>',
        box(135, 805, 44, 3, '#c3ccc9', 1.5),
    ])


def front():
    return ''.join([
        '<defs><linearGradient id="green" x2="100%" y2="100%">'
        '<stop stop-color="#093325"/><stop offset="1" stop-color="#0d6543"/>'
        '</linearGradient><linearGradient id="fade" x2="0" y2="100%">'
        '<stop stop-color="#0b4934"/><stop offset="1" stop-color="#0b4934" stop-opacity="0"/>'
        '</linearGradient></defs>',
        box(0, 0, 770, 1080, 'url(#green)'),
        brand(42, 46, 66, 'white'),
        box(484, 67, 244, 33, '#1b7252', 16),
        text('YETKAZIB BERISH MAVJUD', 499, 89, 14.6, 'white', True, .7),
        text('Do‘kon o‘zi', 42, 197, 69, 'white', True, -2.7),
        text('uyingizga keladi!', 42, 274, 69, GOLD, True, -2.7),
        text('Besh Kashtan ilovasi ishga tushdi.', 46, 325, 23, 'white', True),
        text('Kerakli mahsulotlarni tanlang — manzilingizga yetkazib beramiz.',
             46, 356, 20.4, '#e5f5e9'),
        picture(SOURCE / 'hero.png', 0, 373, 770, 493, cover=True),
        box(0, 373, 770, 32, 'url(#fade)'),
        app_phone(),
        box(0, 867, 770, 213, '#fffaf0'),
        box(0, 863, 770, 5, GOLD),
        box(42, 881, 166, 166, '#ffffff', 12, '#dbe4da'),
        vector(V2 / 'besh-kashtan-app-qr.svg', 47, 886, 156, 156, crisp=True),
        text('Ilovani yuklab oling', 232, 924, 35, INK, True, -.6),
        text('QR kodni telefon kamerasi bilan skanerlang.', 233, 952, 19, '#365948'),
        vector(SOURCE / 'app-store.svg', 233, 977, 174, 58),
        picture(SOURCE / 'google-play.png', 416, 963, 225, 86),
    ])


def category(x, y, w, name, desc, asset):
    return ''.join([
        box(x, y, w, 88, '#ffffff', 14, '#dce6dd'),
        picture(asset, x + 7, y + 7, 101, 74, 9, cover=True),
        text(name, x + 119, y + 38, 20.5 if len(name) > 16 else 22, INK, True, -.3),
        text(desc, x + 119, y + 62, 16.7, '#415e52'),
    ])


def step(index, y, title, description):
    return ''.join([
        box(43, y, 41, 41, GOLD, 12),
        text(str(index), 56, y + 29, 22, INK, True),
        text(title, 102, y + 18, 22, INK, True),
        text(description, 102, y + 44, 17.6, '#324f43'),
    ])


def back():
    stores = ASSETS / 'stores'
    return ''.join([
        box(0, 0, 770, 1080, '#f7faf5'),
        box(0, 0, 770, 111, '#0b4532'),
        brand(42, 36, 51, 'white'),
        text('MAHSULOTLAR  /  BUYURTMA', 446, 69, 14.6, '#dcf2e4', True, 1),
        text('Bir ilovada nimalar bor?', 42, 165, 37, INK, True, -.9),
        category(42, 189, 336, '1005 Xozmak', 'Xo‘jalik mollari', ASSETS / 'categories' / 'household' / 'tools.webp'),
        category(390, 189, 338, 'Oziq-ovqat', 'Kundalik mahsulotlar', stores / 'grocery.webp'),
        category(42, 287, 336, 'Go‘sht mahsulotlari', 'Mol va qo‘y go‘shti', ASSETS / 'products' / 'meat' / 'beef-meat.webp'),
        category(390, 287, 338, 'Pokiza Halol', 'Shashlik va marinovka', stores / 'shashlik.webp'),
        category(42, 385, 686, 'Ofiyat', 'Milliy taomlar', MARKETING / 'ofiyat-app-2026-11' / 'ofiyat-food-hero.png'),
        '<path d="M42 499H728" stroke="#d4e3d8"/>',
        text('Qanday buyurtma beriladi?', 42, 548, 37, INK, True, -.9),
        step(1, 574, 'Ilovani yuklab oling', 'Old tomondagi QR kodni skanerlang yoki ilovani qidiring.'),
        step(2, 640, 'Mahsulotlarni savatga qo‘shing', 'Kerakli do‘konni oching va mahsulotlarni tanlang.'),
        step(3, 706, 'Telefon raqamingizni tasdiqlang', 'Xaritada yetkazish manzilingizni belgilang.'),
        step(4, 772, 'Buyurtmani tasdiqlang', 'Buyurtma holatini ilovada kuzatib boring.'),
        box(42, 853, 686, 143, '#0b4532', 16),
        text('Ilovani do‘kondan qidirish', 61, 891, 24, 'white', True),
        text('ANDROID · GOOGLE PLAY', 61, 929, 14, '#b5e6ca', True, .85),
        text('IPHONE · APP STORE', 398, 929, 14, '#b5e6ca', True, .85),
        text('Kashtan Market', 61, 965, 24, 'white', True),
        text('Besh Kashtan', 398, 965, 24, 'white', True),
        '<path d="M374 912V971" stroke="#387760"/>',
        text('Mahsulotlar va yetkazib berish imkoniyati manzilingizga bog‘liq.',
             42, 1036, 16.1, '#486155'),
    ])


def render_png(path, content, width, height, view_box):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" '
           f'xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{height}" '
           f'viewBox="{view_box}" preserveAspectRatio="none" font-family="Noto Sans">'
           f'{content}</svg>')
    # The controlled layout can embed several high-resolution local photos.
    stream = Gio.MemoryInputStream.new_from_data(svg.encode('utf-8'), None)
    layer = Rsvg.Handle.new_from_stream_sync(stream, None, Rsvg.HandleFlags.FLAG_UNLIMITED, None)
    surface = cairo.ImageSurface(cairo.FORMAT_RGB24, width, height)
    viewport = Rsvg.Rectangle()
    viewport.width, viewport.height = width, height
    if not layer.render_document(cairo.Context(surface), viewport):
        raise RuntimeError(f'Failed to render {path.name}')
    raw = io.BytesIO()
    surface.write_to_png(raw)
    png = raw.getvalue()
    # Add 300 dpi metadata immediately after IHDR; pixel data is unchanged.
    length, kind = struct.unpack('>I4s', png[8:16])
    assert (length, kind) == (13, b'IHDR')
    chunk = b'pHYs' + struct.pack('>IIB', 11811, 11811, 1)
    phys = struct.pack('>I', len(chunk) - 4) + chunk + struct.pack('>I', zlib.crc32(chunk))
    path.write_bytes(png[:33] + phys + png[33:])
    print(path)


def export(name, content):
    render_png(DEST / f'besh-kashtan-flayer-{name}.png', content, WIDTH, HEIGHT, '0 0 770 1080')


if __name__ == '__main__':
    export('old', front())
    export('orqa', back())
