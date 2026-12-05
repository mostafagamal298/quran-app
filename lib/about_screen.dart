// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'mushaf/tafsir.dart';
import 'worship/adhkar.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  static const _appVersion = '1.0.0';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final adhkar = ref.watch(adhkarLibraryProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('حول التطبيق')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'نور القرآن',
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 4),
                Text('الإصدار $_appVersion', style: theme.textTheme.bodyMedium),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  color: colors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'تطوير: المهندس مصطفى جمال',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'تطبيق لقراءة القرآن الكريم وسماعه مع التفسير والأذكار ومواقيت الصلاة',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text('المصادر', style: theme.textTheme.titleLarge),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text(
                          'نص المصحف: النص العثماني من مشروع Tanzil',
                        ),
                        onTap: () =>
                            _openSource(context, Uri.https('tanzil.net')),
                      ),
                      const Divider(indent: 16, endIndent: 16),
                      ListTile(
                        title: const Text(
                          'التفسير: التفسير الميسّر (QuranEnc)',
                        ),
                        subtitle: const Text(
                          '${Tafsir.publisher} · الإصدار ${Tafsir.version}',
                        ),
                        onTap: () => _openSource(context, Tafsir.sourceUrl),
                      ),
                      const Divider(indent: 16, endIndent: 16),
                      ListTile(
                        title: const Text(
                          'الأذكار: حصن المسلم — سعيد بن علي بن وهف القحطاني',
                        ),
                        subtitle: adhkar == null ? null : Text(adhkar.edition),
                        onTap: adhkar == null
                            ? null
                            : () => _openSource(context, adhkar.url),
                      ),
                      const Divider(indent: 16, endIndent: 16),
                      const ListTile(
                        title: Text('التسجيلات الصوتية: EveryAyah وMP3Quran'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSource(BuildContext context, Uri url) async {
    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذّر فتح المصدر')));
    }
  }
}
