"""Everything a package needs when it is only a deb in debs/ and has no entry in tools.json.

The name, description and so on come from the deb's control file, and the icon from
inside the deb. The images are written to assets/auto/<package>/ on every build, so do
not edit them there: to use your own icon, put it in assets/<package>/icon.png.
"""
import colorsys
import io
import os
import plistlib
import re
import struct
import subprocess
import tarfile
import zlib

from PIL import Image, ImageChops, ImageDraw, ImageFilter

BG = (8, 9, 13)
COLORS = ["#3b82f6", "#8b5cf6", "#ec4899", "#f97316", "#14b8a6", "#22c55e"]
MAX_PNG = 8 * 1024 * 1024
KINDS = {"themes": ("ثيم أيقونات", "Icon theme"), "applications": ("تطبيق", "App"), "utilities": ("أداة مساعدة", "Utility")}


def slug_for(package):
    return re.sub(r"[^A-Za-z0-9._-]", "-", package).strip(".") or "package"


# ---------------------------------------------------------------- icon

def plain_png(data):
    """Xcode writes app icons in Apple's own PNG variant (CgBI). Turn one into an image."""
    chunks, pos, body = [], 8, b""
    while pos + 8 <= len(data):
        size, kind = struct.unpack(">I4s", data[pos:pos + 8])
        content = data[pos + 8:pos + 8 + size]
        pos += size + 12
        if kind == b"IDAT":
            body += content
        elif kind == b"IHDR":
            chunks.append((kind, content))
    chunks += [(b"IDAT", zlib.compress(zlib.decompress(body, -15))), (b"IEND", b"")]
    out = data[:8] + b"".join(struct.pack(">I", len(c)) + k + c + struct.pack(">I", zlib.crc32(k + c)) for k, c in chunks)
    b, g, r, a = Image.open(io.BytesIO(out)).convert("RGBA").split()
    return Image.merge("RGBa", (r, g, b, a)).convert("RGBA")  # its colors are premultiplied


def open_png(data):
    image = plain_png(data) if data[12:16] == b"CgBI" else Image.open(io.BytesIO(data)).convert("RGBA")
    w, h = image.size
    return image if w >= 20 and abs(w - h) <= 0.05 * w else None


def deb_pngs(deb):
    """The images in the deb that can be its icon, as three groups: theme icons, app icons, settings icons."""
    raw = subprocess.run(["dpkg-deb", "--fsys-tarfile", deb], capture_output=True, check=True).stdout
    files, names = {}, set()
    with tarfile.open(fileobj=io.BytesIO(raw)) as tar:
        for m in tar:
            if not m.isfile() or m.size > MAX_PNG:
                continue
            path = "/" + m.name.removeprefix(".").lstrip("/")
            if path.lower().endswith(".png"):
                files[path] = tar.extractfile(m).read()
            elif "/PreferenceLoader/Preferences/" in path and path.endswith(".plist"):
                try:
                    names.add(re.sub(r"(@\dx)?\.png$", "", str(plistlib.loads(tar.extractfile(m).read())["entry"]["icon"])))
                except Exception:
                    pass  # an old-style plist, or one without an icon: "icon" below still finds the usual name
    theme, app, prefs = {}, {}, {}
    for path, data in files.items():
        base = os.path.basename(path)
        stem = re.sub(r"(@\dx)?(~\w+)?\.png$", "", base)
        if "/IconBundles/" in path:
            bundle = re.sub(r"-(large|[\d.]+x[\d.]+)$", "", stem)
            if len(data) > len(theme.get(bundle, b"")):
                theme[bundle] = data
        elif re.search(r"/Applications/[^/]+\.app/[^/]+$", path) and re.match(r"(app)?icon", stem, re.I):
            app[path] = data
        elif "/PreferenceLoader/Preferences/" in path or re.search(r"/PreferenceBundles/[^/]+\.bundle/[^/]+$", path):
            if stem in names or stem.lower() == "icon":
                prefs[path] = data
    return [theme[k] for k in sorted(theme)], list(app.values()), list(prefs.values())


def open_all(blobs):
    out = []
    for data in blobs:
        try:
            image = open_png(data)
        except Exception:
            continue  # a damaged image: try the others
        if image:
            out.append(image)
    return out


def rounded(image, size=512):
    image = image.resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 2, size * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 2 - 1, size * 2 - 1), radius=size * 0.45, fill=255)
    image.putalpha(ImageChops.multiply(image.getchannel("A"), mask.resize((size, size), Image.LANCZOS)))
    return image


def rgb(color):
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def default_icon(package):
    """A box on a colored tile. The color depends on the package, so it stays the same."""
    c = rgb(COLORS[zlib.crc32(package.encode()) % len(COLORS)])
    tile = Image.new("RGBA", (512, 512))
    draw = ImageDraw.Draw(tile)
    for y in range(512):
        k = 1.15 - 0.55 * y / 511
        draw.line((0, y, 511, y), fill=tuple(min(255, int(v * k)) for v in c) + (255,))
    dark = tuple(int(v * 0.6) for v in c)
    draw.polygon([(256, 116), (386, 182), (256, 248), (126, 182)], fill="white")
    draw.polygon([(126, 206), (244, 266), (244, 402), (126, 340)], fill="white")
    draw.polygon([(386, 206), (268, 266), (268, 402), (386, 340)], fill="white")
    draw.line([(190, 149), (322, 215)], fill=dark, width=16)
    return tile


def find_icon(deb):
    themes, apps, prefs = (open_all(g) for g in deb_pngs(deb))
    if len(themes) >= 4:  # one icon says little about a whole theme: show four of them
        tile = Image.new("RGBA", (512, 512), (24, 26, 35, 255))
        for i in range(4):
            part = rounded(themes[i * len(themes) // 4], 200)
            tile.alpha_composite(part, (42 + 228 * (i % 2), 42 + 228 * (i // 2)))
        return tile
    for group in (themes, apps, prefs):
        if group:
            return max(group, key=lambda im: im.width)
    return None


# ---------------------------------------------------------------- header, banner

def tint_of(icon, package):
    """The strongest color of the icon, kept dark enough for white text on it."""
    small = icon.resize((32, 32)).convert("RGBA")
    weights = {}
    data = small.tobytes()
    for i in range(0, len(data), 4):
        r, g, b, a = data[i:i + 4]
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if a > 128 and s > 0.35 and v > 0.3:
            weights[int(h * 12) % 12] = weights.get(int(h * 12) % 12, []) + [(h, s, v)]
    if sum(map(len, weights.values())) < 60:
        return COLORS[zlib.crc32(package.encode()) % len(COLORS)]
    best = max(weights.values(), key=len)
    h, s, v = (sum(c[i] for c in best) / len(best) for i in range(3))
    return "#%02x%02x%02x" % tuple(int(c * 255) for c in colorsys.hsv_to_rgb(h, max(s, 0.55), min(max(v, 0.6), 0.85)))


def cover(icon, tint, w, h):
    image = Image.new("RGB", (w, h), BG)
    for color, box, strength in ((rgb(tint), (0.5, -0.5, 1.2, 0.7), 0.5), ((118, 247, 225), (-0.2, 0.7, 0.35, 1.4), 0.2)):
        glow = Image.new("L", (w // 4, h // 4), 0)
        ImageDraw.Draw(glow).ellipse([v * (w // 4 if i % 2 == 0 else h // 4) for i, v in enumerate(box)], fill=int(255 * strength))
        image.paste(Image.new("RGB", (w, h), color), mask=glow.filter(ImageFilter.GaussianBlur(h // 32)).resize((w, h), Image.BICUBIC))
    size = int(h * 0.42)
    part = icon.resize((size, size), Image.LANCZOS)
    image.paste(part, ((w - size) // 2, (h - size) // 2), part)
    return image


# ---------------------------------------------------------------- texts

def describe(package, deb, root):
    """The entry tools.json would have for this package, and the images it needs."""
    control = subprocess.run(["dpkg-deb", "-f", deb], capture_output=True, check=True).stdout.decode("utf-8", "replace")
    fields, key = {}, None
    for line in control.split("\n"):
        if line[:1] in (" ", "\t") and key:
            fields[key] += "\n" + ("" if line.strip() == "." else line.strip())
        elif ":" in line:
            key, value = line.split(":", 1)
            fields[key] = value.strip()
    slug = slug_for(package)
    own = os.path.join(root, "assets", slug, "icon.png")
    icon = None
    try:
        icon = Image.open(own).convert("RGBA") if os.path.exists(own) else find_icon(deb)
    except Exception as error:
        print(f"warning: no icon read from {os.path.basename(deb)}: {error}")
    if icon is None:
        print(f"note: {package} has no icon of its own, using the default one")
        icon = default_icon(package)
    icon = rounded(icon)
    tint = tint_of(icon, package)
    out = os.path.join(root, "assets", "auto", slug)
    os.makedirs(out, exist_ok=True)
    icon.save(os.path.join(out, "icon.png"))
    cover(icon, tint, 1500, 750).save(os.path.join(out, "header.jpg"), quality=86)
    cover(icon, tint, 790, 444).save(os.path.join(out, "banner.jpg"), quality=86)

    kind = KINDS.get(fields.get("Section", "").lower(), ("أداة جيلبريك", "Jailbreak tweak"))
    name = fields.get("Name") or package
    text = fields.get("Description", "").strip() or name
    firmware = re.search(r"firmware\s*\(>=\s*([\d.]+)", fields.get("Depends", ""))
    author = re.sub(r"\s*<[^>]*>", "", fields.get("Author") or fields.get("Maintainer") or "").strip()
    entry = {"package": package, "name": name, "tint": tint, "auto": True,
             "tagline": {"ar": kind[0], "en": kind[1]}, "about": {"ar": text, "en": text}, "features": {"ar": [], "en": []}}
    if firmware:
        entry["ios_min"] = firmware.group(1)
    if author:
        entry["author"] = author
    return "auto/" + slug, entry
