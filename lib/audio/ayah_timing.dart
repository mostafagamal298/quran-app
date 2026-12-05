class AyahTiming {
  const AyahTiming(this.ayah, this.start, this.end);

  final int ayah;
  final Duration start;
  final Duration end;

  List<int> toRow() => [ayah, start.inMilliseconds, end.inMilliseconds];

  static List<AyahTiming> fromRows(Object? rows, int ayahCount) {
    if (rows is! List) return const [];
    final timings = <AyahTiming>[];
    var previousEnd = 0;
    for (final row in rows) {
      if (row case [int ayah, int start, int end]
          when ayah >= 1 &&
              ayah <= ayahCount &&
              start >= previousEnd &&
              end > start) {
        timings.add(
          AyahTiming(
            ayah,
            Duration(milliseconds: start),
            Duration(milliseconds: end),
          ),
        );
        previousEnd = end;
      }
    }
    return List.unmodifiable(timings);
  }
}
