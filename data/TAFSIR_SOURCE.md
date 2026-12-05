# Tafsir Al-Muyassar

The King Fahd Glorious Quran Printing Complex in Madinah published Tafsir
Al-Muyassar. This app bundles the Arabic edition distributed by
[QuranEnc.com](https://quranenc.com/en/browse/arabic_moyassar/), edition key
`arabic_moyassar`, version 1.0.1.

The app's JSON is the unchanged decompressed
[Quran-text-assets export](https://github.com/m-alhamry/Quran-text-assets/blob/d551c28c101b535b6274c8bf0093fefdc820684f/data/arabic_moyassar/1.0.1-0be5879f4792c674.json.gz),
obtained by cloning that public repository and decompressing the file with
`gzip -dc`. Its import script reads the QuranEnc per-surah API responses and
preserves the tafsir text and footnotes. The bundled file retains the edition
metadata and source transcript. The coverage test checks all 6,236 entries
against the surah and ayah references in the app's Tanzil asset.

| File | SHA-256 |
| --- | --- |
| Published gzip export | `0be5879f4792c674d1a58a202cec0e3420fab11b67559887f17fc1797d892ff8` |
| Bundled JSON | `8960c39d7756ef57e8054e59aa96a87872cbc4aa2a30ae49a29ddcff30cf2a78` |

[QuranEnc's terms](https://quranenc.com/en/home/api/) permit redistribution with
the original content, attribution, and version information preserved.
