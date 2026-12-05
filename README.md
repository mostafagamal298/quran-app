# quran-app
## Milestone 1

- `lib/main.dart` starts the Arabic-first Flutter app shell.
- `android/` and `ios/` contain the platform runners for Android API 24+ and iOS 15+.
- `pubspec.yaml` bundles `data/quran-uthmani-numbered.txt` directly. See the
  [source verification report](data/VERIFICATION.md) for Tanzil attribution and provenance.
- `test/` covers app startup and the bundled Quran text.

### Bundle verification

`flutter analyze`, `flutter test`, and `flutter build bundle` passed with
Flutter 3.50.2. The asset test loaded the text through Flutter and verified
**114 surahs and 6,236 ayahs**, sequential numbering, and nonempty ayah text.

The built Flutter asset is byte-for-byte identical to the supplied numbered
file. Its SHA-256 matches the source report:
`7f30c647331a61100ebf24a80507dc0fcdd9f2df97f1312b5b2dfcb982a7f326`.
First and last ayahs were also checked against the supplied file for surahs
1, 2, 9, 36, 55, 112, and 114.
