"""Generate the original small RAW, Photoshop and GIF fixtures for Compositor B1."""

from base64 import b64decode
from pathlib import Path
from struct import pack


TARGET = Path(__file__).resolve().parents[1] / "app/Tests/CompositorBatchB1Fixtures"


def dng():
    width, height = 384, 320
    preview_width, preview_height = 96, 80

    def short(*values):
        return 3, len(values), pack("<" + "H" * len(values), *values)

    def long(*values):
        return 4, len(values), pack("<" + "I" * len(values), *values)

    def ascii_value(value):
        data = value.encode("ascii") + bytes(1)
        return 2, len(data), data

    def fraction(*values, signed=False):
        kind = "i" if signed else "I"
        data = b"".join(pack("<" + kind * 2, numerator, denominator) for numerator, denominator in values)
        return (10 if signed else 5), len(values), data

    swatches = [(1.0, 1.0, 1.0), (1.5, 1.0, 0.65), (0.7, 1.35, 0.8), (0.65, 0.9, 1.6)]
    mosaic = bytearray()
    for y in range(height):
        for x in range(width):
            level = 540 + 4 * y
            channel = ((0, 1), (1, 2))[y % 2][x % 2]
            mosaic.extend(pack("<H", int(level * swatches[x // (width // 4)][channel]) + 64))

    thumbnail = bytearray()
    for y in range(preview_height):
        for x in range(preview_width):
            base = 48 + y
            thumbnail.extend(int(base * value) for value in swatches[x // (preview_width // 4)])

    root_tags = {
        254: long(1), 256: long(preview_width), 257: long(preview_height), 258: short(8, 8, 8),
        259: short(1), 262: short(2), 271: ascii_value("IOSPS"), 272: ascii_value("Synthetic"),
        273: long(0), 274: short(6), 277: short(3), 278: long(preview_height),
        279: long(len(thumbnail)), 284: short(1), 330: long(0),
        50706: (1, 4, bytes((1, 4, 0, 0))), 50707: (1, 4, bytes((1, 1, 0, 0))),
        50708: ascii_value("IOSPS Synthetic"),
        50721: fraction((3241, 1000), (-1537, 1000), (-499, 1000), (-969, 1000), (1876, 1000),
                        (42, 1000), (56, 1000), (-204, 1000), (1057, 1000), signed=True),
        50728: fraction((1, 1), (1, 1), (1, 1)), 50730: fraction((0, 1), signed=True),
        50778: short(21),
    }
    raw_tags = {
        254: long(0), 256: long(width), 257: long(height), 258: short(16), 259: short(1),
        262: short(32803), 273: long(0), 277: short(1), 278: long(height), 279: long(len(mosaic)),
        284: short(1), 33421: short(2, 2), 33422: (1, 4, bytes((0, 1, 1, 2))),
        50710: (1, 3, bytes((0, 1, 2))), 50711: short(1), 50713: short(1, 1),
        50714: short(64), 50717: long(4095), 50718: fraction((1, 1), (1, 1)),
        50719: long(0, 0), 50720: long(width, height), 50829: long(0, 0, height, width),
    }

    def directory(tags, offset):
        data_start = offset + 2 + len(tags) * 12 + 4
        entries, overflow = bytearray(pack("<H", len(tags))), bytearray()
        for tag, (kind, count, value) in sorted(tags.items()):
            entries.extend(pack("<HHI", tag, kind, count))
            if len(value) <= 4:
                entries.extend(value.ljust(4, bytes(1)))
            else:
                entries.extend(pack("<I", data_start + len(overflow)))
                overflow.extend(value)
                if len(overflow) % 2:
                    overflow.extend(bytes(1))
        return entries + bytes(4) + overflow

    raw_offset = 8 + len(directory(root_tags, 8))
    preview_offset = raw_offset + len(directory(raw_tags, raw_offset))
    root_tags[330] = long(raw_offset)
    root_tags[273] = long(preview_offset)
    raw_tags[273] = long(preview_offset + len(thumbnail))
    return b"II" + pack("<HI", 42, 8) + directory(root_tags, 8) + directory(raw_tags, raw_offset) + thumbnail + mosaic


def photoshop(large, artboards=False):
    width, height = 64, 48
    plane = width * height
    def sized(data):
        return pack(">Q" if large else ">I", len(data)) + data

    def extra(key, data):
        return b"8BIM" + key + pack(">I", len(data)) + data + bytes(len(data) % 2)

    def unicode_value(value):
        encoded = value.encode("utf-16be")
        return pack(">I", len(encoded) // 2) + encoded

    def key(value):
        data = value.encode("ascii")
        return pack(">I", 0 if len(data) == 4 else len(data)) + data

    def descriptor(kind, fields, versioned=False):
        fields = list(fields)
        body = bytes(4) + key(kind) + pack(">I", len(fields))
        body += b"".join(key(name) + value for name, value in fields)
        return (pack(">I", 16) if versioned else b"") + body

    def board(left, right):
        rect = descriptor("Rct1", ((label, b"doub" + pack(">d", value)) for label, value in [
            ("Left", left), ("Top ", 0), ("Rght", right), ("Btom", height)
        ]))
        return extra(b"artb", descriptor("artb", [("artboardRect", b"Objc" + rect)], versioned=True))

    def text_layer():
        text = descriptor("TxLr", [("Txt ", b"TEXT" + unicode_value("生日快乐"))], versioned=True)
        geometry = pack(">H6dH", 1, 1, 0, 0, 1, 4, 23, 50)
        return extra(b"TySh", geometry + text)

    def layer(name, blend, bounds, channels, metadata=b"", mask=b""):
        record = pack(">iiiiH", *bounds, len(channels))
        for identifier, data in channels:
            record += pack(">h", identifier) + pack(">Q" if large else ">I", len(data) + 2)
        encoded_name = name.encode("utf-16be")
        details = pack(">I", len(mask)) + mask + bytes(4) + bytes(4)
        details += extra(b"luni", pack(">I", len(encoded_name) // 2) + encoded_name) + metadata
        record += b"8BIM" + blend + bytes((255, 0, 0, 0)) + pack(">I", len(details)) + details
        return record, b"".join(bytes(2) + data for _, data in channels)

    def color(r, g, b):
        return [(0, bytes([r]) * plane), (1, bytes([g]) * plane), (2, bytes([b]) * plane)]

    bounds = (0, 0, height, width)
    mask = pack(">iiiiBBH", *bounds, 255, 0, 0)
    layers = [
        layer("转换示例", b"diss", bounds, color(40, 60, 80)),
        layer("底图", b"norm", bounds, color(84, 160, 205)),
        layer("组结束", b"norm", (0, 0, 0, 0), [], extra(b"lsct", pack(">I", 3))),
        layer("混合蒙版", b"mul ", bounds, color(220, 160, 100) + [(-2, bytes(range(64)) * height)], mask=mask),
        layer("分组合成", b"pass", (0, 0, 0, 0), [], extra(b"lsct", pack(">I", 1))),
        layer("横排文字", b"norm", (0, 0, 0, 0), [], text_layer()),
    ]
    if artboards:
        layers = []
        for left, right, name in [(0, 32, "第一张"), (32, 64, "第二张")]:
            colors = [(channel, data[:plane // 2]) for channel, data in color(62, 115, 195)]
            layers += [
                layer("画板分隔", b"norm", (0, 0, 0, 0), [], extra(b"lsct", pack(">I", 3))),
                layer("画板内图层", b"norm", (0, left, height, right), colors),
                layer(name, b"pass", (0, 0, 0, 0), [], extra(b"lsct", pack(">I", 1)) + board(left, right)),
            ]
    info = pack(">h", len(layers)) + b"".join(record for record, _ in layers)
    info += b"".join(pixels for _, pixels in layers)
    info += bytes(len(info) % 2)
    header = b"8BPS" + pack(">H", 2 if large else 1) + bytes(6) + pack(">HIIHH", 3, height, width, 8, 3)
    return header + bytes(8) + sized(sized(info) + bytes(4)) + bytes(2) + b"".join(data for _, data in color(86, 160, 205))


def gif():
    # Two 16x16 uniform frames. Clear codes keep the LZW code width at three bits.
    size = 16
    header = b"GIF89a" + pack("<HHBBB", size, size, 0x80, 0, 0)
    header += bytes((64, 94, 200, 240, 168, 60)) + b"!\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00"
    frames = []
    for delay, color in [(8, 0), (24, 1)]:
        codes = [value for _ in range(size * size) for value in (4, color)] + [5]
        stream = sum(value << (index * 3) for index, value in enumerate(codes))
        encoded = stream.to_bytes((len(codes) * 3 + 7) // 8, "little")
        frames.append(b"!\xf9\x04\x00" + pack("<H", delay) + bytes(2)
                      + b"," + pack("<HHHHBB", 0, 0, size, size, 0, 2)
                      + bytes((len(encoded),)) + encoded + bytes(1))
    return header + b"".join(frames) + b";"


if __name__ == "__main__":
    TARGET.mkdir(parents=True, exist_ok=True)
    for name, data in {
        "synthetic.dng": dng(),
        "layers.psd": photoshop(False),
        "layers.psb": photoshop(True),
        "artboards.psd": photoshop(False, artboards=True),
        "motion.gif": gif(),
        "sample.webp": b64decode("UklGRh4AAABXRUJQVlA4TBEAAAAvB8AAAAdQqNIWuf+BiOh/AAA="),
    }.items():
        (TARGET / name).write_bytes(data)
