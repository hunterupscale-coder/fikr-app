"""Builds Fikr's bundled Quran content from source downloads.

Inputs (download these yourself; see ios/Fikr/Resources/Quran/SOURCES.md):
  quran-uthmani.txt   Tanzil Uthmani text, "Text with aya numbers" format (sura|aya|text)
  pickthall.json      fawazahmed0/quran-api edition "eng-mohammedmarmadu" (Pickthall, 1930)
  info.json           fawazahmed0/quran-api info.json (chapter names and verse counts)

Usage:
  python3 ios/scripts/build_quran_content.py <input_dir> ios/Fikr/Resources/Quran

Outputs:
  quran-uthmani.txt   Copied BYTE-FOR-BYTE. Tanzil's licence forbids changing the text.
  en-pickthall.txt    sura|aya|text, with a source header (public-domain translation)
  surahs.json         [{number, name, englishName, arabicName, ayahCount, revelation}]
  juz.json            [{juz, surah, ayah}] start of each of the 30 juz
"""
import json
import shutil
import sys
from pathlib import Path

ARABIC_SURAH_PREFIX = "سُوْرَةُ "


def main(src: Path, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)

    # 1. Arabic: verbatim copy + sanity checks
    quran_src = src / "quran-uthmani.txt"
    text = quran_src.read_text(encoding="utf-8")
    verses = [l for l in text.splitlines() if l.strip() and not l.startswith("#")]
    assert len(verses) == 6236, f"expected 6236 verses, got {len(verses)}"
    assert "Tanzil Quran Text" in text and "CHANGING IT IS NOT ALLOWED" in text, "Tanzil notice missing"
    shutil.copyfile(quran_src, out / "quran-uthmani.txt")

    # 2. English: Pickthall
    pickthall = json.loads((src / "pickthall.json").read_text(encoding="utf-8"))["quran"]
    assert len(pickthall) == 6236, f"expected 6236 translated verses, got {len(pickthall)}"
    lines = [
        "# The Meaning of the Glorious Koran — Mohammed Marmaduke Pickthall (1930).",
        "# Public domain (author died 1936; first published 1930).",
        "# Digital text via github.com/fawazahmed0/quran-api (edition eng-mohammedmarmadu), sourced from tanzil.net.",
        "# Format: sura|aya|text",
    ]
    for v in pickthall:
        t = " ".join(v["text"].split())
        assert t, f"empty translation at {v['chapter']}:{v['verse']}"
        lines.append(f"{v['chapter']}|{v['verse']}|{t}")
    (out / "en-pickthall.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")

    # 3. Surah metadata
    info = json.loads((src / "info.json").read_text(encoding="utf-8"))["chapters"]
    assert len(info) == 114
    surahs = []
    for c in info:
        arabic = c["arabicname"]
        if arabic.startswith(ARABIC_SURAH_PREFIX):
            arabic = arabic[len(ARABIC_SURAH_PREFIX):]
        surahs.append({
            "number": c["chapter"],
            "name": c["name"],
            "englishName": c["englishname"],
            "arabicName": arabic,
            "ayahCount": len(c["verses"]),
            "revelation": "Makkah" if c["revelation"].lower().startswith("mec") else "Madinah",
        })
    assert sum(s["ayahCount"] for s in surahs) == 6236
    (out / "surahs.json").write_text(json.dumps(surahs, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")

    # 4. Juz (para) start positions, for the Ramadan "juz of the day" goal
    starts = {}
    for c in info:
        for v in c["verses"]:
            starts.setdefault(v["juz"], {"juz": v["juz"], "surah": c["chapter"], "ayah": v["verse"]})
    juz = [starts[n] for n in sorted(starts)]
    assert len(juz) == 30 and juz[0] == {"juz": 1, "surah": 1, "ayah": 1}
    (out / "juz.json").write_text(json.dumps(juz) + "\n", encoding="utf-8")

    print(f"OK: 6236 verses, 114 surahs -> {out}")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
