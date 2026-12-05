// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../mushaf/quran.dart';
import '../mushaf/reading_widgets.dart';
import 'audio_library.dart';
import 'playback.dart';
import 'reciter.dart';

Future<void> showRecitationControls(
  BuildContext context,
  Surah surah, {
  required int ayah,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _RecitationControls(surah: surah, ayah: ayah),
);

class RecitationBar extends ConsumerWidget {
  const RecitationBar({super.key, required this.quran, required this.onOpen});

  final Quran quran;
  final void Function(AyahRef) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(recitationProvider);
    final surahNumber = audio.activeSurah;
    if (surahNumber == null) return const SizedBox.shrink();
    final surah = quran.surah(surahNumber);
    final ayah = audio.currentAyah ?? surah.ayahs.first.ref;
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Material(
      color: color,
      child: ListTile(
        onTap: () => onOpen(ayah),
        leading: _PlayPauseButton(audio),
        title: Text(
          audio.currentAyah == null ? surah.name : ayahLabel(quran, ayah),
        ),
        subtitle: Text(audio.activeReciter!.label),
        trailing: IconButton(
          tooltip: 'خيارات التلاوة',
          icon: const Icon(Icons.tune),
          onPressed: () =>
              showRecitationControls(context, surah, ayah: ayah.ayah),
        ),
      ),
    );
  }
}

class _PlayPauseButton extends ConsumerWidget {
  const _PlayPauseButton(this.audio);

  final RecitationState audio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: audio.playing ? 'إيقاف مؤقت' : 'متابعة التلاوة',
      icon: Icon(audio.playing ? Icons.pause : Icons.play_arrow),
      onPressed: audio.activeSurah == null
          ? null
          : ref.read(recitationProvider.notifier).togglePlayback,
    );
  }
}

class _RecitationControls extends ConsumerWidget {
  const _RecitationControls({required this.surah, required this.ayah});

  final Surah surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(recitationProvider);
    final library = ref.watch(audioLibraryProvider);
    final controller = ref.read(recitationProvider.notifier);
    final available = audio.reciter.hasSurah(surah.number);
    final sleepDeadline = audio.sleepDeadline;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(surah.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            DropdownButtonFormField<Reciter>(
              initialValue: audio.reciter,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'القارئ'),
              items: [
                for (final reciter in Reciter.values)
                  DropdownMenuItem(value: reciter, child: Text(reciter.label)),
              ],
              onChanged: (reciter) {
                if (reciter != null) controller.selectReciter(reciter);
              },
            ),
            Text(
              audio.reciter.source,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
            ),
            if (!available)
              const Text('هذه السورة غير متوفّرة بصوت القارئ المختار.'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('تشغيل السورة'),
                  onPressed: available && !audio.loading
                      ? () => controller.playSurah(surah)
                      : null,
                ),
                OutlinedButton(
                  onPressed: available && !audio.loading
                      ? () => controller.playAyah(surah, ayah)
                      : null,
                  child: Text('تشغيل الآية ${arabicNumber(ayah)}'),
                ),
                if (audio.activeSurah != null) _PlayPauseButton(audio),
              ],
            ),
            if (audio.loading) const LinearProgressIndicator(),
            if (audio.issue case final issue?)
              Text(playbackIssueMessage(issue)),
            if (!audio.canRepeat && audio.activeReciter == audio.reciter)
              const Text('توقيت الآيات غير متوفّر لهذا التسجيل.'),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('سرعة التلاوة'),
              trailing: DropdownButton<double>(
                value: audio.speed,
                onChanged: (speed) {
                  if (speed != null) controller.setSpeed(speed);
                },
                items: [
                  for (final speed in [.5, .75, 1.0, 1.25, 1.5, 2.0])
                    DropdownMenuItem(
                      value: speed,
                      child: Text('$speed×', textDirection: TextDirection.ltr),
                    ),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تكرار الآية'),
              value: audio.repeat,
              onChanged: audio.loading || !audio.canRepeat
                  ? null
                  : controller.setRepeat,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bedtime_outlined),
              title: const Text('مؤقّت النوم'),
              subtitle: sleepDeadline == null
                  ? null
                  : Text(
                      'الإيقاف عند ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(sleepDeadline))}',
                    ),
              trailing: PopupMenuButton<int>(
                tooltip: 'ضبط مؤقّت النوم',
                onSelected: (minutes) => controller.setSleepTimer(
                  minutes == 0 ? null : Duration(minutes: minutes),
                ),
                itemBuilder: (_) => [
                  for (final minutes in [5, 15, 30, 60])
                    PopupMenuItem(
                      value: minutes,
                      child: Text('${arabicNumber(minutes)} دقيقة'),
                    ),
                  if (sleepDeadline != null)
                    const PopupMenuItem(value: 0, child: Text('إلغاء المؤقّت')),
                ],
              ),
            ),
            if (library.hasError)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تعذّر فتح تخزين التلاوات'),
                trailing: IconButton(
                  tooltip: 'إعادة المحاولة',
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(audioLibraryProvider),
                ),
              ),
            if (library.value case final data?)
              _DownloadTile(
                library: data,
                reciter: audio.reciter,
                surah: surah,
              ),
          ],
        ),
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({
    required this.library,
    required this.reciter,
    required this.surah,
  });

  final AudioLibrary library;
  final Reciter reciter;
  final Surah surah;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final downloading = library.isDownloading((
        reciter: reciter,
        surah: surah.number,
      ));
      final downloaded = library.isDownloaded(reciter, surah);
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(downloaded ? Icons.offline_pin : Icons.download_outlined),
        title: Text(
          downloading
              ? 'جارٍ تنزيل السورة'
              : downloaded
              ? 'السورة متوفّرة دون إنترنت'
              : 'تنزيل السورة للاستماع دون إنترنت',
        ),
        trailing: downloading
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : null,
        onTap: downloading || downloaded || !reciter.hasSurah(surah.number)
            ? null
            : () async {
                try {
                  await library.download(reciter, surah);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تعذّر تنزيل السورة. حاول مجدّدًا.'),
                      ),
                    );
                  }
                }
              },
      );
    },
  );
}

String playbackIssueMessage(PlaybackIssue issue) => switch (issue) {
  PlaybackIssue.unavailableSurah =>
    'هذه السورة غير متوفّرة بصوت القارئ المختار.',
  PlaybackIssue.unavailableAyah =>
    'تشغيل هذه الآية منفردة غير متوفّر لهذا التسجيل.',
  PlaybackIssue.failed =>
    'تعذّر تشغيل التلاوة. تحقّق من الاتصال أو جرّب تنزيلًا محفوظًا.',
};
