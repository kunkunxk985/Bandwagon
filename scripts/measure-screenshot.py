#!/usr/bin/env python3
"""Measure card boundaries in a screenshot by luminance jumps.

Replaces the pixel-scan snippet that used to live in Docs/DECISIONS.md.
Reads a PNG with only the standard library, walks one row (or column), and
prints every position where the luminance jumps by more than the threshold.

Usage:
    python3 scripts/measure-screenshot.py shot.png --row 120
    python3 scripts/measure-screenshot.py shot.png --column 40 --threshold 0.02

Pick the scan line where only background shows (a card's top padding row for
width, a side padding column for height); a line through the card's text will
report the text edges as card boundaries.
"""
import argparse
import struct
import sys
import zlib


def read_png(path):
    with open(path, 'rb') as f:
        data = f.read()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('not a PNG file')
    pos = 8
    width = height = bit_depth = color_type = None
    idat = b''
    while pos < len(data):
        (length,) = struct.unpack('>I', data[pos:pos + 4])
        ctype = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        if ctype == b'IHDR':
            width, height, bit_depth, color_type = struct.unpack('>IIBB', chunk[:10])
        elif ctype == b'IDAT':
            idat += chunk
        elif ctype == b'IEND':
            break
        pos += 12 + length
    if bit_depth != 8 or color_type not in (0, 2, 6):
        raise ValueError(
            f'unsupported PNG: bit_depth={bit_depth} color_type={color_type} '
            '(need 8-bit gray/RGB/RGBA)')
    channels = {0: 1, 2: 3, 6: 4}[color_type]
    raw = zlib.decompress(idat)
    stride = width * channels
    pixels = []
    prev = bytearray(stride)
    offset = 0
    for _ in range(height):
        ftype = raw[offset]
        offset += 1
        line = bytearray(raw[offset:offset + stride])
        offset += stride
        if ftype == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 0xFF
        elif ftype != 0:
            raise ValueError(f'unknown filter type {ftype}')
        pixels.append(line)
        prev = line

    def lum(x, y):
        row = pixels[y]
        if channels == 1:
            return row[x] / 255
        r, g, b = (row[x * channels] / 255, row[x * channels + 1] / 255,
                   row[x * channels + 2] / 255)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b

    return width, height, lum


def boundaries(values, threshold):
    return [i for i in range(1, len(values))
            if abs(values[i] - values[i - 1]) > threshold]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('png')
    group = ap.add_mutually_exclusive_group(required=True)
    group.add_argument('--row', type=int, help='scan this y row, report x boundaries')
    group.add_argument('--column', type=int, help='scan this x column, report y boundaries')
    ap.add_argument('--threshold', type=float, default=0.015)
    args = ap.parse_args()
    try:
        width, height, lum = read_png(args.png)
    except (OSError, ValueError, zlib.error) as exc:
        ap.error(str(exc))
    if args.row is not None:
        if not 0 <= args.row < height:
            ap.error(f'row {args.row} out of range (height {height})')
        print(' '.join(map(str, boundaries(
            [lum(x, args.row) for x in range(width)], args.threshold))))
    else:
        if not 0 <= args.column < width:
            ap.error(f'column {args.column} out of range (width {width})')
        print(' '.join(map(str, boundaries(
            [lum(args.column, y) for y in range(height)], args.threshold))))


if __name__ == '__main__':
    main()
