import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mushaf/quran.dart';
import 'worship_state.dart';

enum AdhkarCategory {
  morning('أذكار الصباح'),
  evening('أذكار المساء'),
  afterPrayer('الأذكار بعد الصلاة');

  const AdhkarCategory(this.label);

  final String label;
}

sealed class DhikrPart {
  const DhikrPart();

  factory DhikrPart.parse(Object? value) => switch (value) {
    String text when text.trim().isNotEmpty => DhikrText(text),
    {'surah': int surah, 'from': int first, 'to': int last}
        when surah > 0 && first > 0 && last >= first =>
      DhikrVerses(surah, first, last, (value as Map)['opening'] == true),
    _ => throw const FormatException('Invalid dhikr text'),
  };

  String resolve(Quran quran);
}

class DhikrText extends DhikrPart {
  const DhikrText(this.text);

  final String text;

  @override
  String resolve(Quran quran) => text;
}

class DhikrVerses extends DhikrPart {
  const DhikrVerses(this.surah, this.first, this.last, this.opening);

  final int surah;
  final int first;
  final int last;
  final bool opening;

  @override
  String resolve(Quran quran) {
    final verses = quran.surah(surah).ayahs.sublist(first - 1, last);
    return [
      if (opening) quran.surah(1).ayahs.first.text,
      verses.map((ayah) => ayah.text).join(' ۞ '),
    ].join('\n');
  }
}

class Dhikr {
  Dhikr._(Map<String, dynamic> json)
    : id = json['id'] as String,
      number = json['number'] as int,
      page = json['page'] as int,
      repetitions = json['count'] as int,
      categories = (json['categories'] as List)
          .cast<String>()
          .map(AdhkarCategory.values.byName)
          .toSet(),
      parts = _parts(json['text']),
      eveningParts = json['evening'] == null ? null : _parts(json['evening']),
      reference = json['reference'] as String,
      note = json['note'] as String?,
      alternate = json['alternate'] as int? {
    if (id.isEmpty ||
        number <= 0 ||
        page <= 0 ||
        repetitions <= 0 ||
        categories.isEmpty ||
        reference.trim().isEmpty ||
        (alternate != null && (alternate! <= 0 || alternate! >= repetitions))) {
      throw FormatException('Invalid dhikr entry $id');
    }
  }

  final String id;
  final int number;
  final int page;
  final int repetitions;
  final Set<AdhkarCategory> categories;
  final List<DhikrPart> parts;
  final List<DhikrPart>? eveningParts;
  final String reference;
  final String? note;
  final int? alternate;

  List<DhikrPart> textFor(AdhkarCategory category) =>
      category == AdhkarCategory.evening ? eveningParts ?? parts : parts;

  static List<DhikrPart> _parts(Object? value) {
    if (value is! List || value.isEmpty) {
      throw const FormatException('Missing dhikr text');
    }
    return value.map(DhikrPart.parse).toList(growable: false);
  }
}

class AdhkarLibrary {
  const AdhkarLibrary._(
    this.title,
    this.author,
    this.edition,
    this.url,
    this.morningEveningPreamble,
    this.morningEveningPreambleReference,
    this.entries,
  );

  static const asset = 'data/hisn-al-muslim.json';

  final String title;
  final String author;
  final String edition;
  final Uri url;
  final String morningEveningPreamble;
  final String morningEveningPreambleReference;
  final List<Dhikr> entries;

  List<Dhikr> category(AdhkarCategory category) =>
      entries.where((entry) => entry.categories.contains(category)).toList();

  static Future<AdhkarLibrary> load(AssetBundle bundle) async {
    final data =
        jsonDecode(await bundle.loadString(asset)) as Map<String, dynamic>;
    final entries = (data['entries'] as List)
        .cast<Map<String, dynamic>>()
        .map(Dhikr._)
        .toList(growable: false);
    if (entries.map((entry) => entry.id).toSet().length != entries.length ||
        AdhkarCategory.values.any(
          (category) =>
              !entries.any((entry) => entry.categories.contains(category)),
        )) {
      throw const FormatException('Invalid adhkar categories or IDs');
    }
    return AdhkarLibrary._(
      data['title'] as String,
      data['author'] as String,
      data['edition'] as String,
      Uri.parse(data['url'] as String),
      data['morningEveningPreamble'] as String,
      data['morningEveningPreambleReference'] as String,
      entries,
    );
  }
}

final adhkarLibraryProvider = FutureProvider<AdhkarLibrary>(
  (ref) => AdhkarLibrary.load(rootBundle),
);

typedef DhikrCount = ({int repetitions, bool alternate});

final adhkarProgressProvider = NotifierProvider.autoDispose
    .family<AdhkarProgress, Map<String, DhikrCount>, AdhkarCategory>(
      AdhkarProgress.new,
    );

class AdhkarProgress extends Notifier<Map<String, DhikrCount>> {
  AdhkarProgress(this.category);

  final AdhkarCategory category;
  static const emptyCount = (repetitions: 0, alternate: false);

  @override
  Map<String, DhikrCount> build() {
    ref.watch(localDateProvider);
    ref.watch(worshipStoreProvider).requireValue;
    return _read();
  }

  String get _key => 'adhkar:${category.name}';
  String get _day => DateTime.now().toIso8601String().split('T').first;

  Map<String, DhikrCount> _read() {
    final box = ref.read(worshipStoreProvider).requireValue;
    final saved = box.get(_key);
    if (saved is! Map || saved['date'] != _day || saved['counts'] is! Map) {
      return {};
    }
    return {
      for (final MapEntry(:key, :value) in (saved['counts'] as Map).entries)
        if (key is String &&
            value is List &&
            value.length == 2 &&
            value.first is int &&
            (value.first as int) >= 0)
          key: (repetitions: value.first as int, alternate: value[1] == true),
    };
  }

  Future<void> increment(Dhikr dhikr) async {
    final counts = _read();
    final current = counts[dhikr.id] ?? emptyCount;
    if (current.repetitions >= target(dhikr, current)) return;
    counts[dhikr.id] = (
      repetitions: current.repetitions + 1,
      alternate: current.alternate,
    );
    await _save(counts);
  }

  Future<void> setAlternate(Dhikr dhikr, bool alternate) async {
    final counts = _read();
    final current = counts[dhikr.id] ?? emptyCount;
    counts[dhikr.id] = (repetitions: current.repetitions, alternate: alternate);
    await _save(counts);
  }

  Future<void> reset() => _save({});

  static int target(Dhikr dhikr, DhikrCount count) => count.alternate
      ? dhikr.alternate ?? dhikr.repetitions
      : dhikr.repetitions;

  static int completed(Dhikr dhikr, DhikrCount count) =>
      math.min(count.repetitions, target(dhikr, count));

  Future<void> _save(Map<String, DhikrCount> counts) async {
    final box = ref.read(worshipStoreProvider).requireValue;
    final write = box.put(_key, {
      'date': _day,
      'counts': {
        for (final MapEntry(:key, :value) in counts.entries)
          key: [value.repetitions, value.alternate],
      },
    });
    state = counts;
    try {
      await write;
    } catch (_) {
      if (ref.mounted) state = _read();
      rethrow;
    }
  }
}
