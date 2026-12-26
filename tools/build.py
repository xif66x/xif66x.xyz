#!/usr/bin/env python3
"""Builds the package pages of the repo from tools/tools.json and the Packages file.

Writes, for every tool:
  depictions/<slug>/depiction.json   native Sileo page (header, screenshots, AR + EN, compatibility)
  depictions/<slug>/index.html       web page for Zebra / Cydia / browsers
and sileo-featured.json (the banners at the top of the repo in Sileo).

Then adds Icon, Depiction, SileoDepiction and Header to each package in Packages,
so run it right after dpkg-scanpackages and before compressing Packages.

Images live in assets/<slug>/: icon.png, header.jpg, banner.jpg and screenshots/.
Any .png/.jpg you drop in screenshots/ shows up automatically (sorted by name).
"""
import html
import json
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = json.load(open(os.path.join(ROOT, "tools", "tools.json"), encoding="utf-8"))
BASE = DATA["base_url"].rstrip("/")
JB = {"iphoneos-arm": "Rootful", "iphoneos-arm64": "Rootless", "iphoneos-arm64e": "Roothide"}
JB_ORDER = ["Rootful", "Rootless", "Roothide"]


def repair(stanza):
    """dpkg-scanpackages drops the last byte of a field that ends in some Arabic
    letters (such as م), which breaks the text. Read such a field from the deb itself."""
    lines = stanza.split(b"\n")
    for i, line in enumerate(lines):
        try:
            line.decode("utf-8")
        except UnicodeDecodeError:
            deb = re.search(rb"^Filename: *(.+)$", stanza, re.M).group(1).decode("utf-8").strip()
            full = subprocess.run(["dpkg-deb", "-f", os.path.join(ROOT, deb)], capture_output=True, check=True).stdout
            lines[i] = next((f for f in full.split(b"\n") if f.startswith(line)), line)
    return b"\n".join(lines).decode("utf-8", errors="replace")


def read_packages():
    path = os.path.join(ROOT, "Packages")
    raw = open(path, "rb").read() if os.path.exists(path) else b""
    stanzas = [repair(s) for s in re.split(rb"\n[ \t\r]*\n", raw.strip(b"\r\n \t")) if s.strip(b"\r\n \t")]
    out = []
    for s in stanzas:
        fields = []
        for line in s.split("\n"):
            if line.startswith((" ", "\t")) and fields:
                fields[-1][1] += "\n" + line
            elif ":" in line:
                k, v = line.split(":", 1)
                fields.append([k, v.strip()])
        out.append(fields)
    return out


def vkey(v):
    return [int(p) if p.isdigit() else p for p in re.split(r"(\d+)", v)]


def info_for(pkgs, pid):
    entries = [dict(f) for f in pkgs if dict(f).get("Package") == pid]
    if not entries:
        return None
    latest = max((e.get("Version", "0") for e in entries), key=vkey)
    jbs = sorted({JB.get(e.get("Architecture"), e.get("Architecture")) for e in entries},
                 key=lambda j: JB_ORDER.index(j) if j in JB_ORDER else 9)
    cur = [e for e in entries if e.get("Version") == latest]
    size = max(int(e.get("Size", 0)) for e in cur)
    return {"version": latest, "jailbreaks": jbs, "size_kb": round(size / 1024),
            "section": cur[0].get("Section", ""), "depends": cur[0].get("Depends", "")}


def urls(slug):
    a = f"{BASE}/assets/{slug}"
    shots_dir = os.path.join(ROOT, "assets", slug, "screenshots")
    shots = sorted(f for f in os.listdir(shots_dir) if f.lower().endswith((".png", ".jpg", ".jpeg"))) \
        if os.path.isdir(shots_dir) else []
    return {"icon": f"{a}/icon.png", "header": f"{a}/header.jpg", "banner": f"{a}/banner.jpg",
            "shots": [f"{a}/screenshots/{s}" for s in shots],
            "web": f"{BASE}/depictions/{slug}/", "sileo": f"{BASE}/depictions/{slug}/depiction.json"}


def ios_text(t, lang):
    if t.get("ios_min"):
        return f"iOS {t['ios_min']} أو أحدث" if lang == "ar" else f"iOS {t['ios_min']} or newer"
    return "iOS 14 أو أحدث (حسب الجيلبريك)" if lang == "ar" else "iOS 14 or newer (depends on jailbreak)"


def sileo_depiction(slug, t, info, u):
    bullets = lambda lang: "\n".join(f"- {f}" for f in t["features"][lang])
    md_ar = f"## {t['tagline']['ar']}\n\n{t['about']['ar']}\n\n**المميزات:**\n\n{bullets('ar')}"
    md_en = f"## {t['tagline']['en']}\n\n{t['about']['en']}\n\n**Features:**\n\n{bullets('en')}"
    jb = " · ".join(info["jailbreaks"]) if info else "-"
    details = []
    if u["shots"]:
        details.append({"class": "DepictionScreenshotsView", "itemCornerRadius": 12,
                        "itemSize": "{160, 284.44}",
                        "screenshots": [{"url": s, "accessibilityText": t["name"]} for s in u["shots"]]})
    details += [
        {"class": "DepictionHeaderView", "title": "الشرح بالعربي"},
        {"class": "DepictionMarkdownView", "markdown": md_ar, "useSpacing": True},
        {"class": "DepictionSeparatorView"},
        {"class": "DepictionHeaderView", "title": "English"},
        {"class": "DepictionMarkdownView", "markdown": md_en, "useSpacing": True},
        {"class": "DepictionSeparatorView"},
        {"class": "DepictionHeaderView", "title": "التوافق · Compatibility"},
        {"class": "DepictionTableTextView", "title": "iOS", "text": ios_text(t, "en")},
        {"class": "DepictionTableTextView", "title": "Devices · الأجهزة", "text": t["devices"]["en"]},
        {"class": "DepictionTableTextView", "title": "Jailbreak", "text": jb},
        {"class": "DepictionTableTextView", "title": "Works on · يعمل على", "text": t["target"]["en"]},
    ]
    info_tab = [
        {"class": "DepictionHeaderView", "title": "معلومات · Information"},
        {"class": "DepictionTableTextView", "title": "Version · الإصدار", "text": info["version"] if info else "-"},
        {"class": "DepictionTableTextView", "title": "Developer · المطور", "text": DATA["author"]},
        {"class": "DepictionTableTextView", "title": "Size · الحجم", "text": f"{info['size_kb']} KB" if info else "-"},
        {"class": "DepictionTableTextView", "title": "Section · القسم", "text": info["section"] if info else "-"},
        {"class": "DepictionSeparatorView"},
        {"class": "DepictionTableButtonView", "title": "Instagram @xif66x", "action": DATA["instagram"], "openExternal": True},
        {"class": "DepictionTableButtonView", "title": "X (Twitter)", "action": DATA["twitter"], "openExternal": True},
        {"class": "DepictionTableButtonView", "title": "xif66x.xyz", "action": BASE + "/", "openExternal": True},
    ]
    return {"minVersion": "0.4", "class": "DepictionTabView", "headerImage": u["header"],
            "tintColor": t["tint"], "backgroundColor": "#08090d",
            "tabs": [{"tabname": "التفاصيل · Details", "class": "DepictionStackView", "views": details},
                     {"tabname": "معلومات · Info", "class": "DepictionStackView", "views": info_tab}]}


WEB = """<!doctype html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>{name} — xif66x</title>
<link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&family=Space+Grotesk:wght@500;700&display=swap" rel="stylesheet">
<style>
:root{{--tint:{tint};--bg:#08090d;--panel:rgba(255,255,255,.05);--line:rgba(255,255,255,.1);--muted:#9c9eaf}}
*{{box-sizing:border-box;margin:0;padding:0}}body{{background:var(--bg);color:#f7f7fb;font-family:Cairo,-apple-system,sans-serif;line-height:1.75;padding-bottom:40px}}
@media (prefers-color-scheme:light){{:root{{--bg:#f4f5f8;--panel:#fff;--line:rgba(0,0,0,.08);--muted:#6b6e7e}}body{{color:#14151a}}}}
.hero{{width:100%;aspect-ratio:2/1;object-fit:cover;display:block}}
.wrap{{max-width:720px;margin:0 auto;padding:0 16px}}
.top{{display:flex;align-items:center;gap:14px;margin:-34px 0 18px;position:relative}}
.top img{{width:76px;height:76px;border-radius:18px;box-shadow:0 8px 24px rgba(0,0,0,.35)}}
.top h1{{font-family:'Space Grotesk',Cairo,sans-serif;font-size:26px;line-height:1.2;margin-top:28px}}.top p{{color:var(--muted);font-size:14px}}
.shots{{display:flex;gap:10px;overflow-x:auto;scroll-snap-type:x mandatory;padding-bottom:6px;margin-bottom:18px}}
.shots img{{height:340px;border-radius:14px;scroll-snap-align:start;border:1px solid var(--line)}}
.card{{background:var(--panel);border:1px solid var(--line);border-radius:16px;padding:16px 18px;margin-bottom:14px}}
.card h2{{font-size:18px;margin-bottom:6px;color:var(--tint)}}.card ul{{padding-inline-start:20px;margin-top:8px}}
.en{{direction:ltr;text-align:left;font-family:'Space Grotesk',Cairo,sans-serif}}
.en h2,.en li,.en p{{font-family:-apple-system,'Segoe UI',sans-serif}}
table{{width:100%;border-collapse:collapse;font-size:14.5px}}td{{padding:8px 0;border-top:1px solid var(--line)}}tr:first-child td{{border-top:0}}
td:last-child{{text-align:left;color:var(--muted)}}
.chip{{display:inline-block;background:var(--tint);color:#fff;border-radius:99px;padding:1px 10px;font-size:12.5px;margin:2px}}
.links a{{display:block;padding:10px 0;color:var(--tint);text-decoration:none;border-top:1px solid var(--line)}}.links a:first-child{{border-top:0}}
</style></head><body>
<img class="hero" src="{header}" alt="{name}">
<div class="wrap">
<div class="top"><img src="{icon}" alt=""><div><h1>{name}</h1><p>{tagline_ar}</p><p class="en">{tagline_en}</p></div></div>
{shots}
<div class="card"><h2>الشرح</h2><p>{about_ar}</p><ul>{feat_ar}</ul></div>
<div class="card en" dir="ltr"><h2>Description</h2><p>{about_en}</p><ul>{feat_en}</ul></div>
<div class="card"><h2>التوافق · Compatibility</h2><table>
<tr><td>iOS</td><td>{ios_ar}<br><span class="en">{ios_en}</span></td></tr>
<tr><td>الأجهزة · Devices</td><td>{dev_ar} · <span class="en">{dev_en}</span></td></tr>
<tr><td>الجيلبريك · Jailbreak</td><td>{jb}</td></tr>
<tr><td>يعمل على · Works on</td><td>{target_ar} · <span class="en">{target_en}</span></td></tr>
</table></div>
<div class="card"><h2>معلومات · Info</h2><table>
<tr><td>الإصدار · Version</td><td class="en">{version}</td></tr>
<tr><td>المطور · Developer</td><td class="en">{author}</td></tr>
<tr><td>الحجم · Size</td><td class="en">{size}</td></tr>
</table></div>
<div class="card links"><a href="{insta}">Instagram @xif66x</a><a href="{twitter}">X (Twitter)</a><a href="{base}/">xif66x.xyz</a></div>
</div></body></html>
"""


def web_depiction(slug, t, info, u):
    e = html.escape
    li = lambda lang: "".join(f"<li>{e(f)}</li>" for f in t["features"][lang])
    shots = ('<div class="shots">' + "".join(f'<img src="{s}" alt="" loading="lazy">' for s in u["shots"]) + "</div>") if u["shots"] else ""
    return WEB.format(
        name=e(t["name"]), tint=t["tint"], header=u["header"], icon=u["icon"], shots=shots,
        tagline_ar=e(t["tagline"]["ar"]), tagline_en=e(t["tagline"]["en"]),
        about_ar=e(t["about"]["ar"]), about_en=e(t["about"]["en"]), feat_ar=li("ar"), feat_en=li("en"),
        ios_ar=e(ios_text(t, "ar")), ios_en=e(ios_text(t, "en")),
        dev_ar=e(t["devices"]["ar"]), dev_en=e(t["devices"]["en"]),
        jb="".join(f'<span class="chip">{j}</span>' for j in (info["jailbreaks"] if info else [])),
        target_ar=e(t["target"]["ar"]), target_en=e(t["target"]["en"]),
        version=e(info["version"] if info else "-"), author=e(DATA["author"]),
        size=f"{info['size_kb']} KB" if info else "-",
        insta=DATA["instagram"], twitter=DATA["twitter"], base=BASE)


def patch_packages(pkgs, by_pkg):
    blocks = []
    for fields in pkgs:
        pid = dict(fields).get("Package")
        if pid in by_pkg:
            add = by_pkg[pid]
            fields = [f for f in fields if f[0] not in add]
            fields += [[k, v] for k, v in add.items()]
        blocks.append("\n".join(f"{k}: {v}" for k, v in fields))
    with open(os.path.join(ROOT, "Packages"), "w", encoding="utf-8") as f:
        f.write("\n\n".join(blocks) + "\n\n")


def main():
    # Packages listed under "hidden" in tools.json stay in debs/ but are not offered in the source.
    pkgs = [p for p in read_packages() if dict(p).get("Package") not in DATA.get("hidden", [])]
    by_pkg, banners = {}, []
    for slug, t in DATA["tools"].items():
        info = info_for(pkgs, t["package"])
        u = urls(slug)
        d = os.path.join(ROOT, "depictions", slug)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "depiction.json"), "w", encoding="utf-8") as f:
            json.dump(sileo_depiction(slug, t, info, u), f, ensure_ascii=False, indent=1)
        with open(os.path.join(d, "index.html"), "w", encoding="utf-8") as f:
            f.write(web_depiction(slug, t, info, u))
        by_pkg[t["package"]] = {"Icon": u["icon"], "Depiction": u["web"],
                                "SileoDepiction": u["sileo"], "Header": u["header"]}
        if info:
            banners.append({"url": u["banner"], "title": t["name"].split(" ")[0],
                            "package": t["package"], "hideShadow": False})
    with open(os.path.join(ROOT, "sileo-featured.json"), "w", encoding="utf-8") as f:
        json.dump({"class": "FeaturedBannersView", "itemSize": "{263, 148}", "itemCornerRadius": 12,
                   "banners": banners}, f, ensure_ascii=False, indent=1)
    if pkgs:
        patch_packages(pkgs, by_pkg)
    print(f"built {len(DATA['tools'])} depictions, patched {sum(1 for p in pkgs if dict(p).get('Package') in by_pkg)} package entries")


if __name__ == "__main__":
    main()
