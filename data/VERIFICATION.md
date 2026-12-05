# Quran text asset — verification report

**Source:** Tanzil Project (tanzil.net), Uthmani text, downloaded 2026-12-05 from
`https://tanzil.net/pub/download/index.php?quranType=uthmani&outType=txt-2`
(with pause marks, sajdah signs, rub el-hizb, alef, tatweel). License: CC BY 3.0 —
credit Tanzil Project and link to tanzil.net (see the header comments inside the file).

## Files
- `quran-uthmani-numbered.txt` — 1,396,684 bytes, one ayah per line, format `surah|ayah|text`.
  This is the asset to bundle in the Flutter app.
- `quran-uthmani.txt` — 1,360,543 bytes, same text in plain one-ayah-per-line format
  (no numbers). Kept as a cross-check; not needed by the app.

## Integrity verification (run 2026-12-05, Python)
- Total ayah lines: **6,236** ✅
- Distinct surahs: **114** (1–114) ✅
- Sequential numbering and per-surah ayah counts match the canonical Tanzil table
  exactly (e.g. Al-Fatiha 7, Al-Baqarah 286, An-Nas 6) ✅
- No empty ayah texts ✅
- Plain and numbered files contain identical ayah texts in the same order ✅
- Spot checks ✅
  - 1:1 — بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ
  - 2:255 — starts ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَيُّ...
  - 36:1 — يسٓ (with Basmala prepended, as Tanzil formats it)
  - 55:1 — ٱلرَّحْمَٰنُ (with Basmala prepended)
  - 112:1 — قُلْ هُوَ ٱللَّهُ أَحَدٌ (with Basmala prepended)
  - 114:6 — مِنَ ٱلْجِنَّةِ وَٱلنَّاسِ

## Hashes (SHA-256)
- `quran-uthmani-numbered.txt`: `7f30c647331a61100ebf24a80507dc0fcdd9f2df97f1312b5b2dfcb982a7f326`
- `quran-uthmani.txt`: `0fa31b4f07d72bf85e8052575a33315566322eb905bef7d839b100ac0ef7b683`

## Note for Codex
Tanzil's `txt-2` format prepends the Basmala to the first ayah of every surah
except Al-Fatiha (1:1, where it IS the ayah) and At-Tawbah (9:1, no Basmala).
Handle that when parsing/splitting ayahs for display, per AGENTS.md.
Do NOT modify this file's contents — it is the verified source of truth.
