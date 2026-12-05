# AGENTS.md — Complete Quran App (Flutter, Android + iOS)

You are building a complete, production-quality Quran application for Mostafa Gamal, to be published on Google Play and the Apple App Store. Work step by step through the milestones below. After each milestone, run the app/tests, summarize what you built, and list anything blocked. Do not skip verification steps.

## Tech stack
- **Flutter** (latest stable) + Dart — one codebase for Android and iOS.
- Offline-first: the full Quran text and tafsir ship inside the app; audio is streamed with optional per-surah download and caching.
- State management: Riverpod or Bloc (pick one, stay consistent).
- Local storage: Hive or SQLite (sqflite) for bookmarks, last-read position, settings, downloaded audio index.
- Target: Android (min SDK 24+) and iOS 15+. Arabic-first RTL UI, with English as a second UI language.

## ⛔ Critical data rules — never break these
1. **Quranic text must come ONLY from a verified source file**, never from your own knowledge: use the Tanzil Uthmani text (tanzil.net) or the King Fahd Glorious Quran Printing Complex text. Download it as a data file, bundle it as an asset, and load text from that file at runtime. Never type, generate, complete, or paraphrase any verse yourself.
2. After importing the text, **verify integrity**: exactly 114 surahs, 6,236 ayahs, and spot-check the first and last ayah of several surahs against the source. Report the verification result.
3. Audio recitation: use a reputable per-ayah audio source (e.g. mp3quran.net or everyayah.com). Include several reciters; **Sheikh Hazaa Al-Balushi must be one of them**.
4. Tafsir: use one named open tafsir source (e.g. Al-Muyassar) from a downloadable dataset; cite the source in the app's About screen. Never write your own tafsir.
5. Hadith/adhkar texts: only from a bundled, sourced dataset — never generated.
6. Anywhere the Prophet Muhammad's name appears in app texts, it must be followed by «صلى الله عليه وسلم».

## Features (all of them)
1. **Mushaf reading** — full Quran by surah and by page (604 pages), Uthmani script, adjustable font size, night mode, tap an ayah for options.
2. **Audio** — play per-ayah and per-surah, reciter picker, playback speed, repeat ayah, sleep timer, background playback with media notification, download surahs for offline listening.
3. **Tafsir** — view tafsir for any ayah.
4. **Search** — full-text Arabic search across all ayahs (diacritic-insensitive), jump to result in context.
5. **Bookmarks & last read** — bookmark ayahs, auto-save last-read position, favorites list.
6. **Adhkar** — morning/evening adhkar and post-prayer adhkar from the bundled sourced dataset, with counters.
7. **Prayer times & Qibla** — prayer times by location (use a calculation library + a reliable API fallback), next-prayer countdown, Qibla compass.
8. **Daily ayah** — a verse of the day on the home screen + optional daily notification.
9. **Settings** — UI language (Arabic/English), font size, reciter default, notifications on/off, theme (light/dark/system).

## Design
- Clean, warm, reverent design; Arabic-first RTL done properly (test both directions).
- No images depicting prophets or Quranic figures anywhere in the app.
- App name (working title): «نور القرآن» — confirm with Mostafa before finalizing store assets.

## Milestones (in order)
1. Project scaffold + folder structure + bundled verified Quran text asset + integrity verification report.
2. Mushaf reading (surah list, reader, page mode) + last-read + bookmarks.
3. Audio engine (streaming, background playback, downloads) + reciter picker incl. Hazaa Al-Balushi.
4. Tafsir view + search.
5. Adhkar + prayer times + Qibla + daily ayah + notifications.
6. Settings, English UI, polish, icon + splash.
7. Release readiness: Android release build (AAB) + iOS build notes, store listing draft (Arabic + English descriptions), privacy policy draft, screenshot plan.

## Working rules
- Commit after each milestone with a clear message.
- Write unit tests for: text integrity (counts), search, prayer-time calculation sanity, bookmark persistence.
- If a data source is unreachable, stop and report — never substitute generated religious text.
- Keep all religious content decisions conservative: when unsure about a text or a ruling, flag it for Mostafa instead of guessing.
