"""Draws the made-up screenshots for the "Missed payments" page, and writes what is on them.

    uv run --no-project --with pillow python tool/make_samples.py

The app, shops and payments are invented, and every image says so at the top and bottom. The
answers in samples.json are prepared by hand from what is drawn here. They are not live readings,
and the page says that when it shows one.

Afterwards run tool/sync_shared.sh. The gateway has a copy, so that a visitor without a code only
has to send a sample's code. It reads back a list made of a recording's `words`, and no others.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

APP = Path(__file__).resolve().parent.parent / "app"
OUT = APP / "assets/samples"
WIDTH, HEIGHT = 720, 1280
INK, MUTED, GREEN, RED, PAPER = "#17251f", "#5c6b63", "#0b7a4b", "#b3261e", "#ffffff"


def font(size, weight="Regular"):
    return ImageFont.truetype(APP / f"assets/fonts/NotoSans-{weight}.ttf", size)


class Screen:
    def __init__(self, title):
        self.image = Image.new("RGB", (WIDTH, HEIGHT), PAPER)
        self.draw = ImageDraw.Draw(self.image)
        for top in (0, HEIGHT - 64):
            self.draw.rectangle((0, top, WIDTH, top + 64), fill="#ffe08a")
            self.write(WIDTH / 2, top + 32, "SAMPLE, NOT REAL", 28, "Bold", anchor="mm")
        self.write(40, 116, title, 34, "SemiBold", anchor="lm")

    def write(self, x, y, text, size, weight="Regular", fill=INK, anchor="mm"):
        """Returns where the text is, from 0 to 1 across the image."""
        self.draw.text((x, y), text, font=font(size, weight), fill=fill, anchor=anchor)
        left, top, right, bottom = self.draw.textbbox(
            (x, y), text, font=font(size, weight), anchor=anchor
        )
        return [
            round(left / WIDTH, 4),
            round(top / HEIGHT, 4),
            round(right / WIDTH, 4),
            round(bottom / HEIGHT, 4),
        ]

    def save(self, name):
        # A few flat colours, so a small palette is enough.
        self.image.quantize(64).save(OUT / name, optimize=True)


def note(file, box, confidence=1.0):
    return {
        "confidence": confidence,
        "sources": [{"filename": f"{file}.png", "page_num": 1, "bbox_norm": box}],
    }


def receipt(name, payee, amount, when, reference, smudged=None):
    s = Screen("LeafPay")
    s.draw.ellipse((310, 220, 410, 320), fill=GREEN)
    s.draw.line((335, 272, 353, 292, 387, 250), fill=PAPER, width=10, joint="curve")
    done = s.write(360, 370, "Payment successful", 36, "SemiBold", GREEN)
    cost = s.write(360, 480, f"₹{amount}", 92, "Bold")
    if smudged:
        left, top, right, bottom = (int(v * n) for v, n in zip(cost, (WIDTH, HEIGHT) * 2))
        middle = (left + 95, top - 10, right - 40, bottom + 10)
        s.image.paste(s.image.crop(middle).filter(ImageFilter.GaussianBlur(13)), middle)
    paid = s.write(360, 610, payee, 40, "SemiBold")
    s.write(360, 664, "Paid to", 26, fill=MUTED)
    day, time = when
    at = s.write(360, 760, f"{day}, {time}", 30)
    number = s.write(360, 830, f"UPI Ref {reference}", 26, fill=MUTED)
    s.write(360, 960, "LeafPay is a made-up app.", 24, fill=MUTED)
    s.save(name)
    return {
        "result": {
            "payee_name": payee,
            "amount_inr": smudged or amount,
            "direction": "debit",
            "date": day,
            "time": time,
            "status": "Payment successful",
            "upi_reference": reference,
            "app_name": "LeafPay",
        },
        "annotations": {
            "payee_name": note(1, paid),
            "amount_inr": note(1, cost, 0.46 if smudged else 1.0),
            "date": note(1, at),
            "time": note(1, at),
            "status": note(1, done),
            "upi_reference": note(1, number),
        },
        "pages": 1,
    }


def history(name, file, groups):
    s = Screen("LeafPay  ·  Payment history")
    rows, notes, y = [], [], 200
    for day, payments in groups:
        on = s.write(40, y, day, 28, "SemiBold", MUTED, "lm")
        y += 70
        for payee, time, amount, status in payments:
            came_in = amount > 0
            s.draw.ellipse((40, y - 26, 92, y + 26), fill="#d9ead3")
            s.write(66, y, payee[0], 28, "Bold", GREEN)
            paid = s.write(116, y - 18, payee, 32, "SemiBold", anchor="lm")
            at = s.write(116, y + 24, f"{time}{f'  ·  {status}' if status else ''}", 24,
                         fill=RED if status else MUTED, anchor="lm")
            cost = s.write(680, y, f"{'+' if came_in else '-'} ₹{abs(amount)}", 34, "Bold",
                           GREEN if came_in else INK, "rm")
            s.draw.line((116, y + 62, 680, y + 62), fill="#e3e8e5", width=2)
            y += 124
            rows.append({
                "payee_name": payee,
                "amount_inr": abs(amount),
                "direction": "credit" if came_in else "debit",
                "date": day,
                "time": time,
                "status": status,
            })
            notes.append({
                "payee_name": note(file, paid),
                "amount_inr": note(file, cost),
                "direction": note(file, cost),
                "date": note(file, on),
                "time": note(file, at),
            })
        y += 24
    s.save(name)
    return rows, notes


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    basket = ("Banyan Basket", "6:15 PM", -308, None)
    first = history("history_1.png", 1, [
        ("Today", [
            ("Gulmohar Meals", "1:10 PM", -140, None),
            ("Fern Tea Stall", "9:05 AM", -20, None),
        ]),
        ("Yesterday", [("Neem Books", "7:45 PM", -250, "Failed"), basket]),
    ])
    # The same list, scrolled down, so one payment is on both.
    second = history("history_2.png", 2, [
        ("Yesterday", [
            basket,
            ("R K Traders", "4:20 PM", -85, None),
            ("Asha", "11:30 AM", 500, None),
        ]),
    ])
    (OUT / "samples.json").write_text(json.dumps({
        "about": "Made up. Drawn and written by tool/make_samples.py. The answers are prepared, "
                 "not live readings.",
        "images": [
            {
                "code": "receipt",
                "title": "A receipt",
                "detail": "One payment that no alert caught",
                "kind": "receipt",
                "files": ["receipt.png"],
                "prepared": receipt("receipt.png", "Marigold Pharmacy", 112,
                                    ("Today", "6:40 PM"), "900000000112"),
            },
            {
                "code": "history",
                "title": "A payment list",
                "detail": "Two screenshots that overlap, with payments the ledger already has",
                "kind": "history",
                "files": ["history_1.png", "history_2.png"],
                "prepared": {
                    "result": {"source": "LeafPay", "rows": first[0] + second[0]},
                    "annotations": {"rows": first[1] + second[1]},
                    "pages": 2,
                },
            },
            {
                "code": "smudged",
                "title": "A smudged receipt",
                "detail": "An amount that can’t be read for sure",
                "kind": "receipt",
                "files": ["smudged.png"],
                "prepared": receipt("smudged.png", "Sri Print Point", 185,
                                    ("Today", "4:05 PM"), "900000000185", smudged=165),
            },
        ],
        "recordings": [
            {
                "code": "metro_hindi",
                "title": "Metro, in Hindi",
                "file": "sample_metro_hindi.mp3",
                "words": ["metro", "मेट्रो", "gulmohar", "गुलमोहर", "ticket", "fare",
                          "travel", "₹60"],
                "seconds": 2,
                "prepared": {
                    "text": "मैंने गुलमोहर मेट्रो में ₹60 दिए।",
                    "output": '{"expenses":[{"amount_inr":60,"what":"metro","payee":'
                              '"Gulmohar Metro","when":null,"paid_by":null}],"unclear":[]}',
                    "language_code": "hi-IN",
                },
            },
            {
                "code": "cafe_english",
                "title": "Café, in English",
                "file": "sample_cafe_english.mp3",
                "words": ["café", "cafe", "neem", "coffee", "food", "bill", "₹240"],
                "seconds": 4,
                "prepared": {
                    "text": "I paid ₹240 at Neem Café.",
                    "output": '{"expenses":[{"amount_inr":240,"what":"café","payee":'
                              '"Neem Café","when":null,"paid_by":null}],"unclear":[]}',
                    "language_code": "en-IN",
                },
            },
        ],
        "ledger": [
            {"days_ago": 0, "time": "09:04", "merchant": "Fern Tea Stall", "category": "food", "rupees": 20,
             "source": "alert", "app": "phonePe"},
            {"days_ago": 0, "time": "08:40", "merchant": "Gulmohar Metro", "category": "travel", "rupees": 60,
             "source": "alert", "app": "googlePay"},
            {"days_ago": 1, "time": "16:21", "merchant": "RKT SAMPLE STORE", "category": "shopping", "rupees": 85,
             "source": "alert", "app": "unknown"},
            {"days_ago": 1, "time": "08:41", "merchant": "Gulmohar Metro", "category": "travel", "rupees": 60,
             "source": "alert", "app": "googlePay"},
            {"days_ago": 2, "time": "13:15", "merchant": "Gulmohar Meals", "category": "food", "rupees": 140,
             "source": "alert", "app": "phonePe"},
        ],
    }, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
