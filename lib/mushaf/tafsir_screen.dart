// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'quran.dart';
import 'reading_widgets.dart';
import 'tafsir.dart';

class TafsirScreen extends ConsumerWidget {
  const TafsirScreen({super.key, required this.quran, required this.ayah});

  final Quran quran;
  final Ayah ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tafsir = ref.watch(tafsirProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(Tafsir.name)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: tafsir.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton.icon(
                  onPressed: () => ref.invalidate(tafsirProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('تعذّر فتح التفسير. إعادة المحاولة'),
                ),
              ),
              data: (data) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    ayahLabel(quran, ayah.ref),
                    style: theme.textTheme.titleMedium,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      ayah.text,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontFamily: 'Amiri Quran',
                        fontSize: 28,
                        height: 1.95,
                      ),
                    ),
                  ),
                  const Divider(),
                  const SizedBox(height: 16),
                  SelectableText(
                    data.entries[ayah.ref] ?? 'تعذّر العثور على تفسير الآية',
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.8),
                  ),
                  const SizedBox(height: 20),
                  const TafsirCredit(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TafsirCredit extends StatelessWidget {
  const TafsirCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.menu_book_outlined),
      title: const Text(Tafsir.name),
      subtitle: const Text(
        '${Tafsir.publisher}\nالمصدر ${Tafsir.source} · الإصدار ${Tafsir.version}',
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: () async {
        final opened = await launchUrl(
          Tafsir.sourceUrl,
          mode: LaunchMode.externalApplication,
        );
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر فتح ${Tafsir.source}')),
          );
        }
      },
    );
  }
}
