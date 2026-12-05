import 'quran.dart';

typedef SearchMatches = ({List<Surah> surahs, List<Ayah> ayahs});

final _marks = RegExp(
  r'[\u0610-\u061A\u0640\u064B-\u065F\u06D6-\u06ED\u200C-\u200F]',
);
final _spaces = RegExp(r'\s+');
final _alefs = RegExp('[أإآٱ]');
const _daggerAlef = '\u0670';

String _normalize(String text) =>
    _normalizeLetters(text)
        .replaceAll(_daggerAlef, '')
        .replaceAll(_spaces, ' ')
        .trim();

String _normalizeLetters(String text) => text
    .replaceAll(_marks, '')
    .replaceAll(_alefs, 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

class QuranSearch {
  QuranSearch(Quran quran)
    : _surahs = [
        for (final surah in quran.surahs) (surah, _normalize(surah.name)),
      ],
      _ayahs = [
        for (final surah in quran.surahs)
          for (final ayah in surah.ayahs)
            (
              ayah,
              _normalize(ayah.text),
              ayah.text.contains(_daggerAlef)
                  ? _normalizeLetters(ayah.text).replaceAll(_spaces, ' ').trim()
                  : null,
            ),
      ];

  final List<(Surah, String)> _surahs;
  final List<(Ayah, String, String?)> _ayahs;

  SearchMatches find(String input) {
    final query = _normalize(input);
    if (query.isEmpty) return (surahs: const [], ayahs: const []);

    // An Uthmani dagger alef can also be typed as a regular alef, as in
    // العالمين. Keep it optional at its original position for this match.
    final spelling = query.contains('ا')
        ? RegExp(
            query
                .split('')
                .map((letter) {
                  return letter == 'ا'
                      ? '[ا$_daggerAlef]'
                      : RegExp.escape(letter);
                })
                .join('$_daggerAlef*'),
          )
        : null;

    return (
      surahs: [
        for (final (surah, name) in _surahs)
          if (name.contains(query)) surah,
      ],
      ayahs: [
        for (final (ayah, text, withDaggerAlef) in _ayahs)
          if (text.contains(query) ||
              (withDaggerAlef != null &&
                  (spelling?.hasMatch(withDaggerAlef) ?? false)))
            ayah,
      ],
    );
  }
}
