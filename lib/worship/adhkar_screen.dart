// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../mushaf/quran.dart';
import '../mushaf/reading_widgets.dart';
import 'adhkar.dart';
import 'worship_state.dart';

class AdhkarScreen extends ConsumerWidget {
  const AdhkarScreen({super.key, required this.quran});

  final Quran quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(adhkarLibraryProvider);
    final store = ref.watch(worshipStoreProvider);
    return DefaultTabController(
      length: AdhkarCategory.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذكار'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              for (final category in AdhkarCategory.values)
                Tab(text: category.label),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: switch ((library.hasValue, store.hasValue)) {
            (true, true) => TabBarView(
              children: [
                for (final category in AdhkarCategory.values)
                  _AdhkarList(
                    library: library.requireValue,
                    category: category,
                    quran: quran,
                  ),
              ],
            ),
            _ when library.hasError || store.hasError => Center(
              child: FilledButton.icon(
                onPressed: () {
                  if (library.hasError) ref.invalidate(adhkarLibraryProvider);
                  if (store.hasError) ref.invalidate(worshipStoreProvider);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('تعذّر فتح الأذكار. إعادة المحاولة'),
              ),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

class AdhkarCredit extends ConsumerWidget {
  const AdhkarCredit({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(adhkarLibraryProvider);
    return library.hasValue ? _Credit(library.requireValue) : const SizedBox();
  }
}

class _Credit extends StatelessWidget {
  const _Credit(this.library);

  final AdhkarLibrary library;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.menu_book_outlined),
    title: Text(library.title),
    subtitle: Text('${library.author} · ${library.edition}'),
    trailing: const Icon(Icons.open_in_new, size: 18),
    onTap: () async {
      final opened = await launchUrl(
        library.url,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر فتح نسخة الكتاب')));
      }
    },
  );
}

class _AdhkarList extends ConsumerWidget {
  const _AdhkarList({
    required this.library,
    required this.category,
    required this.quran,
  });

  final AdhkarLibrary library;
  final AdhkarCategory category;
  final Quran quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = library.category(category);
    final progress = ref.watch(adhkarProgressProvider(category));
    final controller = ref.read(adhkarProgressProvider(category).notifier);
    final completed = entries.where((dhikr) {
      final count = progress[dhikr.id] ?? AdhkarProgress.emptyCount;
      return count.repetitions >= AdhkarProgress.target(dhikr, count);
    }).length;
    final heading =
        'تم ${arabicNumber(completed)} من ${arabicNumber(entries.length)}';
    final afterPrayer = category == AdhkarCategory.afterPrayer;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView.builder(
          key: PageStorageKey(category),
          padding: const EdgeInsets.all(16),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Credit(library),
                  const SizedBox(height: 8),
                  if (!afterPrayer) ...[
                    Text(library.morningEveningPreamble),
                    Text(
                      library.morningEveningPreambleReference,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(heading, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: completed / entries.length,
                    semanticsLabel: heading,
                  ),
                  if (afterPrayer)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: progress.isEmpty
                            ? null
                            : () => _save(context, controller.reset()),
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('بدء العدّ لصلاة أخرى'),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
              );
            }
            final dhikr = entries[index - 1];
            final count = progress[dhikr.id] ?? AdhkarProgress.emptyCount;
            final target = AdhkarProgress.target(dhikr, count);
            final total = AdhkarProgress.completed(dhikr, count);
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final part in dhikr.textFor(category))
                      _DhikrText(part: part, quran: quran),
                    const SizedBox(height: 8),
                    Text(
                      'حصن المسلم ${arabicNumber(dhikr.number)} (ص ${arabicNumber(dhikr.page)}) · ${dhikr.reference}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (dhikr.note case final note?)
                      dhikr.alternate == null
                          ? Text(note)
                          : Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FilterChip(
                                label: Text(note),
                                selected: count.alternate,
                                onSelected: (selected) => _save(
                                  context,
                                  controller.setAlternate(dhikr, selected),
                                ),
                              ),
                            ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      key: ValueKey('${category.name}:${dhikr.id}'),
                      onPressed: total == target
                          ? null
                          : () => _save(context, controller.increment(dhikr)),
                      icon: Icon(
                        total == target ? Icons.check : Icons.touch_app,
                      ),
                      label: Text(
                        total == target
                            ? 'اكتمل · ${arabicNumber(target)}'
                            : 'تسجيل تكرار · ${arabicNumber(total)} من ${arabicNumber(target)}',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context, Future<void> write) async {
    try {
      await write;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تعذّر حفظ العدّ')));
      }
    }
  }
}

class _DhikrText extends StatelessWidget {
  const _DhikrText({required this.part, required this.quran});

  final DhikrPart part;
  final Quran quran;

  static final _name = RegExp(r'مُحَمَّد(?:ًا|ٍ)(?: ﷺ)?');

  @override
  Widget build(BuildContext context) {
    final text = part.resolve(quran);
    final style = Theme.of(context).textTheme.titleLarge!
        .copyWith(height: 1.65);
    if (part is DhikrVerses) {
      return Text(text, style: style.copyWith(fontFamily: 'Amiri Quran'));
    }

    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in _name.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(offset, match.start)));
      final name = match.group(0)!;
      if (name.endsWith(' ﷺ')) {
        spans.add(
          TextSpan(
            text: '${name.substring(0, name.length - 2)} صلى الله عليه وسلم',
          ),
        );
      } else {
        spans.add(TextSpan(text: name));
        // The parenthetical honorific is visually distinct from the quote
        // where the corresponding words do not appear in the printing.
        spans.add(
          TextSpan(
            text: ' صلى الله عليه وسلم',
            style: style.copyWith(
              fontSize: 15,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        );
      }
      offset = match.end;
    }
    spans.add(TextSpan(text: text.substring(offset)));
    return Text.rich(TextSpan(style: style, children: spans));
  }
}
