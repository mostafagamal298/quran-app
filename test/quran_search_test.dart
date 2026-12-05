import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf/quran.dart';
import 'package:quran_app/mushaf/quran_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuranSearch search;

  setUpAll(() async => search = QuranSearch(await Quran.load(rootBundle)));

  Iterable<AyahRef> ayahs(String query) =>
      search.find(query).ayahs.map((ayah) => ayah.ref);

  test('an unvocalized query finds diacritized text', () {
    expect(ayahs('قل هو الله احد'), [(surah: 112, ayah: 1)]);
  });

  test('all four common alef variants return the same ayah', () {
    for (final alef in ['ا', 'أ', 'إ', 'آ']) {
      final query = 'لا إكراه في الدين'.replaceFirst('إ', alef);
      expect(ayahs(query), [(surah: 2, ayah: 256)]);
    }
  });

  test('folds teh marbuta with heh and yeh with alef maksura', () {
    final expected = [(surah: 18, ayah: 10)];
    expect(ayahs('اوى الفتية إلى الكهف'), expected);
    expect(ayahs('اوي الفتيه الي الكهف'), expected);
  });

  test('finds the expected ayah for a known phrase', () {
    expect(ayahs('لا تأخذه سنة ولا نوم'), [(surah: 2, ayah: 255)]);
  });

  test('matches a Uthmani dagger alef as a plain alef or an omitted mark', () {
    const expected = (surah: 1, ayah: 2);
    expect(ayahs('الحمد لله رب العالمين'), contains(expected));
    expect(ayahs('الحمد لله رب العلمين'), contains(expected));
  });

  test('matches surah names with the same normalization', () {
    expect(search.find('الاخلاص').surahs.map((surah) => surah.number), [112]);
  });
}
