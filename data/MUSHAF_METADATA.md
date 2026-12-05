# Mushaf metadata

`mushaf-metadata.json` contains Arabic surah names, expected ayah counts, and
the first numbered ayah on each of the 604 Madani Mushaf pages. It contains
no verse text. During loading, the app resolves each page start against the
numbered Tanzil asset and takes all ayahs up to the next page start.

- Metadata comes from [Tanzil Quran Metadata v1.0](https://tanzil.net/docs/quran_metadata),
  © 2008–2009 Tanzil.info, CC BY. The
  [pinned mirror](https://github.com/myquranapp/quran-data/blob/26640f1968bf7aeea9b64fbb83aca56e9e122daf/quran-data.xml)
  has SHA-256 `8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a`.
  The JSON extracts the XML's `suras/sura` attributes `name` and `ayas` and
  `pages/page` attributes `sura` and `aya`, in ascending `index` order.
- All 604 starts were cross-checked against the Madani data in
  [Quran for Android](https://github.com/quran/quran_android/blob/195f32813dc9bfeb3994da110cb829abcc7f5405/pages/data/madani/src/main/kotlin/com/quran/labs/androidquran/pages/data/madani/MadaniDataSource.kt).
- The reader uses [Amiri Quran 1.003](https://github.com/aliftype/amiri/releases/tag/1.003)
  under the [SIL Open Font License](fonts/OFL.txt).

The bundled ayah text and its attribution are documented in [VERIFICATION.md](VERIFICATION.md).
