// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../audio/recitation_controls.dart';
import 'quran.dart';
import 'reader_screen.dart';
import 'reading_state.dart';
import 'reading_widgets.dart';
import 'search_screen.dart';
import 'tafsir_screen.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key, required this.quran});

  final Quran quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastRead = ref.watch(
      readingProvider.select((state) => state.position),
    );
    final resume = lastRead != null && quran.contains(lastRead.ref)
        ? lastRead
        : null;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('نور القرآن'),
        actions: [
          IconButton(
            tooltip: 'البحث',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SearchScreen(quran: quran),
              ),
            ),
          ),
          IconButton(
            tooltip: 'العلامات',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _BookmarksScreen(quran: quran),
              ),
            ),
          ),
          IconButton(
            tooltip: 'حول التطبيق',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _AboutScreen()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: RecitationBar(
          quran: quran,
          onOpen: (ayah) => ReaderScreen.open(context, quran, (
            ref: ayah,
            mode: ReadingMode.surah,
          )),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (resume != null)
                          Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: theme.colorScheme.primaryContainer,
                            child: ListTile(
                              key: const Key('resume-reading'),
                              leading: const Icon(Icons.history),
                              title: const Text('متابعة القراءة'),
                              subtitle: Text(ayahLabel(quran, resume.ref)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () =>
                                  ReaderScreen.open(context, quran, resume),
                            ),
                          ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.auto_stories_outlined),
                          label: const Text('تصفح صفحات المصحف'),
                          onPressed: () => ReaderScreen.open(context, quran, (
                            ref: resume?.ref ?? quran.page(1).first.ref,
                            mode: ReadingMode.page,
                          )),
                        ),
                        const SizedBox(height: 20),
                        Text('السور', style: theme.textTheme.titleMedium),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: quran.surahs.length,
                  itemBuilder: (context, index) {
                    final surah = quran.surahs[index];
                    return Column(
                      children: [
                        ListTile(
                          key: ValueKey('surah-${surah.number}'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),
                          leading: CircleAvatar(
                            child: Text(arabicNumber(surah.number)),
                          ),
                          title: Text(surah.name),
                          subtitle: Text(ayahCountLabel(surah.ayahs.length)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => ReaderScreen.open(context, quran, (
                            ref: surah.ayahs.first.ref,
                            mode: ReadingMode.surah,
                          )),
                        ),
                        const Divider(indent: 16, endIndent: 16),
                      ],
                    );
                  },
                ),
                SliverToBoxAdapter(
                  child: Center(
                    child: TextButton(
                      onPressed: () async {
                        final opened = await launchUrl(
                          Uri.https('tanzil.net'),
                          mode: LaunchMode.externalApplication,
                        );
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تعذّر فتح tanzil.net'),
                            ),
                          );
                        }
                      },
                      child: const Text(
                        'النص القرآني من مشروع تنزيل · tanzil.net',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookmarksScreen extends ConsumerWidget {
  const _BookmarksScreen({required this.quran});

  final Quran quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarks =
        ref
            .watch(readingProvider.select((state) => state.bookmarks))
            .where(quran.contains)
            .toList()
          ..sort((a, b) {
            final surahOrder = a.surah.compareTo(b.surah);
            return surahOrder == 0 ? a.ayah.compareTo(b.ayah) : surahOrder;
          });

    return Scaffold(
      appBar: AppBar(title: const Text('العلامات')),
      body: SafeArea(
        top: false,
        child: bookmarks.isEmpty
            ? const Center(child: Text('لا توجد علامات محفوظة'))
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView.separated(
                    itemCount: bookmarks.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final ayah = bookmarks[index];
                      return ListTile(
                        leading: const Icon(Icons.bookmark),
                        title: Text(ayahLabel(quran, ayah)),
                        subtitle: Text(
                          'صفحة ${arabicNumber(quran.pageOf(ayah))}',
                        ),
                        onTap: () => ReaderScreen.open(context, quran, (
                          ref: ayah,
                          mode: ReadingMode.surah,
                        )),
                        trailing: IconButton(
                          tooltip: 'إزالة العلامة',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => saveReadingChange(
                            context,
                            ref
                                .read(readingProvider.notifier)
                                .setBookmark(ayah, false),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}

class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حول التطبيق')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: const [TafsirCredit()],
            ),
          ),
        ),
      ),
    );
  }
}
