#!/usr/bin/env python3
"""Build reMarkable Paper Pro templates.

Generates, for each template:
  templates/<name>.template   native JSON template (source of truth, human-readable)
  dist/<uuid>.template|.metadata|.content   rm_methods files ready to copy to the device
  previews/<name>.svg         approximate preview (not pixel-exact to the device)

Coordinates are written relative to the *paper*, which on the Paper Pro is
landscape-width (2160 px) even in portrait. Every x is emitted as
"paperOriginX + N" so the page fills the screen in landscape with no blank bars.

Usage: python3 build.py
"""
import base64
import json
import os
import time

ROOT = os.path.dirname(os.path.abspath(__file__))

PAPER_W = 2160          # landscape width = paper width on Paper Pro
PREVIEW_H = 2880        # what the first portrait screen shows (2160 / 0.75)
M = 96                  # side margin
INNER = PAPER_W - 2 * M

# Gallery 3 friendly: strong, near-pigment colors, used only as thin accents.
GRAY_TEXT = "#707070"
RULE = "#B8B8B8"
WRITE_LINE = "#C4C4C4"
DOT = "#A0A0A0"
C_CARRY = "#707070"     # gray
C_DUMP = "#1F5FBF"      # blue
C_PRIO = "#E0441B"      # red-orange
C_TIME = "#2E8B3E"      # green
C_NOTES = "#C98A00"     # amber (purple dithers badly on Gallery 3)


class Page:
    def __init__(self):
        self.items = []
        self.svg = []
        self._n = 0

    def _id(self, kind):
        self._n += 1
        return f"{kind}-{self._n}"

    # --- primitives -------------------------------------------------------
    def rect(self, x, y, w, h, fill=None, stroke=None, sw=0):
        item = {
            "id": self._id("rect"),
            "type": "path",
            "data": ["M", X(x), Y(y), "L", X(x + w), Y(y), "L", X(x + w), Y(y + h),
                     "L", X(x), Y(y + h), "Z"],
            "strokeWidth": sw,
        }
        if fill:
            item["fillColor"] = fill
        if stroke:
            item["strokeColor"] = stroke
        self.items.append(item)
        self.svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" '
                        f'fill="{fill or "none"}" stroke="{stroke or "none"}" stroke-width="{sw}"/>')

    def line(self, x1, y1, x2, y2, color=WRITE_LINE, sw=2):
        self.items.append({
            "id": self._id("line"),
            "type": "path",
            "data": ["M", X(x1), Y(y1), "L", X(x2), Y(y2)],
            "strokeColor": color,
            "strokeWidth": sw,
        })
        self.svg.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{sw}"/>')

    def text(self, x, y, s, size, bold=False):
        # y is the text baseline. Device text color is the template foreground.
        item = {
            "id": self._id("text"),
            "type": "text",
            "text": s,
            "fontSize": size,
            "position": {"x": X(x), "y": Y(y)},
        }
        if bold:
            item["bold"] = True
        self.items.append(item)
        weight = ' font-weight="bold"' if bold else ""
        self.svg.append(f'<text x="{x}" y="{y}" font-size="{size}" font-family="sans-serif"{weight} fill="#222">{s}</text>')

    def dot_grid(self, x, y, w, pitch, r, color):
        cols = w // pitch
        k = 0.552
        cx, cy = "parentWidth / 2", "parentHeight / 2"
        self.items.append({
            "id": self._id("dots"),
            "type": "group",
            "boundingBox": {"x": X(x), "y": Y(y), "width": pitch, "height": pitch},
            "repeat": {"columns": cols, "rows": "down"},
            "children": [{
                "type": "path",
                "data": [
                    "M", f"{cx} + {r}", cy,
                    "C", f"{cx} + {r}", f"{cy} + {r * k}", f"{cx} + {r * k}", f"{cy} + {r}", cx, f"{cy} + {r}",
                    "C", f"{cx} - {r * k}", f"{cy} + {r}", f"{cx} - {r}", f"{cy} + {r * k}", f"{cx} - {r}", cy,
                    "C", f"{cx} - {r}", f"{cy} - {r * k}", f"{cx} - {r * k}", f"{cy} - {r}", cx, f"{cy} - {r}",
                    "C", f"{cx} + {r * k}", f"{cy} - {r}", f"{cx} + {r}", f"{cy} - {r * k}", f"{cx} + {r}", cy,
                    "Z",
                ],
                "fillColor": color,
                "strokeColor": color,
                "strokeWidth": 0.5,
            }],
        })
        for row in range((PREVIEW_H - y) // pitch):
            for col in range(cols):
                self.svg.append(f'<circle cx="{x + col * pitch + pitch / 2}" cy="{y + row * pitch + pitch / 2}" '
                                f'r="{r}" fill="{color}"/>')

    # --- composites -------------------------------------------------------
    def header(self, x, y, w, label, color, caption=None):
        """Colored tab + label + light rule. Occupies 80 px."""
        self.rect(x, y, 12, 48, fill=color)
        self.text(x + 30, y + 42, label, 40, bold=True)
        if caption:
            self.text(x + w - len(caption) * 15, y + 42, caption, 28)
        self.line(x, y + 66, x + w, y + 66, RULE, 3)

    def checkbox(self, x, y, size=44):
        self.rect(x, y, size, size, stroke=GRAY_TEXT, sw=3)


def X(n):
    return f"paperOriginX + {n}"


def Y(n):
    return f"paperOriginY + {n}"


def daily():
    p = Page()
    right = M + INNER

    # Date, top right
    p.text(right - 520, 140, "Date", 32)
    p.line(right - 430, 148, right, 148, RULE, 3)

    # 1. Carried over: one row, three slots
    y = 190
    p.header(M, y, INNER, "CARRIED OVER", C_CARRY, caption="keep it or drop it")
    slot_w = (INNER - 2 * 48) // 3
    for i in range(3):
        sx = M + i * (slot_w + 48)
        p.checkbox(sx, y + 104)
        p.line(sx + 64, y + 148, sx + slot_w, y + 148)

    # 2. Brain dump (left) + Today's 1-3 (right), fixed height, side by side
    y = 420
    dump_w = int(INNER * 0.58) - 24
    px = M + dump_w + 48
    pw = right - px
    p.header(M, y, dump_w, "BRAIN DUMP", C_DUMP, caption="empty your head")
    p.header(px, y, pw, "TODAY'S 1-3", C_PRIO)
    body = y + 80
    for k in range(1, 8):
        p.line(M, body + 90 * k, M + dump_w, body + 90 * k)

    # #1 is dominant: two task lines, stronger rules, bigger number
    p.text(px, body + 80, "1", 64, bold=True)
    p.line(px + 64, body + 90, right - 64, body + 90, GRAY_TEXT, 3)
    p.line(px + 64, body + 180, right - 64, body + 180, GRAY_TEXT, 3)
    p.checkbox(right - 44, body + 40)
    p.text(px + 64, body + 260, "first step:", 30)
    p.line(px + 230, body + 270, right, body + 270)
    # #2 and #3 are bonus: one line each, lighter
    for n, top in ((2, body + 360), (3, body + 540)):
        p.text(px + 8, top - 12, str(n), 44)
        p.line(px + 64, top, right - 64, top)
        p.checkbox(right - 44, top - 50)
        p.text(px + 64, top + 80, "first step:", 30)
        p.line(px + 230, top + 90, right, top + 90)

    # 3. Loose time chunks: commitments and meetings, 4 lines each
    y = 1200
    col_w = (INNER - 2 * 48) // 3
    for i, label in enumerate(("MORNING", "MIDDAY", "AFTERNOON")):
        cx = M + i * (col_w + 48)
        p.header(cx, y, col_w, label, C_TIME)
        for k in range(1, 5):
            p.line(cx, y + 80 + 90 * k, cx + col_w, y + 80 + 90 * k)

    # 4. Tomorrow, start with (sets up the next day; feeds carried over)
    y = 1720
    p.rect(M, y - 38, 12, 48, fill=C_PRIO)
    p.text(M + 30, y, "Tomorrow, start with:", 36, bold=True)
    p.line(M + 440, y + 10, right, y + 10, GRAY_TEXT, 3)

    # 5. Notes: dot grid that keeps going as the page scrolls down
    y = 1810
    p.header(M, y, INNER, "NOTES", C_NOTES)
    p.dot_grid(M, y + 96, INNER, 60, 2.5, DOT)

    return p


TEMPLATES = [
    # (file name, display name, uuid, builder)
    ("daily", "Daily Focus", "aea1c474-948d-4c3b-9f5e-868ba8840903", daily),
]


def svg_doc(page, width, height):
    body = "\n".join(page.svg)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {PAPER_W} {PREVIEW_H}" '
            f'width="{width}" height="{height}">\n<rect width="{PAPER_W}" height="{PREVIEW_H}" fill="#fff"/>\n'
            f'{body}\n</svg>\n')


def main():
    for d in ("templates", "dist", "previews"):
        os.makedirs(os.path.join(ROOT, d), exist_ok=True)
    now = str(int(time.time() * 1000))
    for fname, display, uuid, build in TEMPLATES:
        page = build()
        tpl = {
            "name": display,
            "author": "remarkable-templates",
            "templateVersion": "1.0.0",
            "formatVersion": 1,
            "categories": ["Productivity"],
            "orientation": "portrait",
            "constants": [],
            "items": page.items,
        }
        with open(os.path.join(ROOT, "templates", f"{fname}.template"), "w") as f:
            json.dump(tpl, f, indent=2)
        with open(os.path.join(ROOT, "previews", f"{fname}.svg"), "w") as f:
            f.write(svg_doc(page, PAPER_W // 2, PREVIEW_H // 2))

        icon = base64.b64encode(svg_doc(page, 150, 200).encode()).decode()
        device_tpl = dict(tpl, iconData=icon, labels=["Productivity"])
        with open(os.path.join(ROOT, "dist", f"{uuid}.template"), "w") as f:
            json.dump(device_tpl, f, indent=2)
        with open(os.path.join(ROOT, "dist", f"{uuid}.metadata"), "w") as f:
            json.dump({
                "createdTime": now, "lastModified": now, "new": False, "parent": "",
                "pinned": False, "source": "com.remarkable.methods",
                "type": "TemplateType", "visibleName": display,
            }, f, indent=2)
        with open(os.path.join(ROOT, "dist", f"{uuid}.content"), "w") as f:
            f.write("{}")
        print(f"built {fname} -> {uuid}")


if __name__ == "__main__":
    main()
