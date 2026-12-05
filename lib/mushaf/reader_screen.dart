import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import 'quran.dart';
import 'reading_state.dart';
import 'reading_widgets.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.quran,
    required this.initialPosition,
  });

  final Quran quran;
  final ReadingPosition initialPosition;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  late ReadingPosition _anchor = widget.initialPosition;
  late AyahRef _visibleAyah = _anchor.ref;
  Quran get _quran => widget.quran;

  void _openAt(AyahRef ayah, ReadingMode mode) {
    setState(() {
      _anchor = (ref: ayah, mode: mode);
      _visibleAyah = ayah;
    });
  }

  void _visibleAyahChanged(AyahRef ayah, ReadingPosition anchor) {
    if (!mounted || _anchor != anchor || !ModalRoute.of(context)!.isActive) {
      return;
    }
    _visibleAyah = ayah;
    unawaited(
      saveReadingChange(
        context,
        ref.read(readingProvider.notifier).savePosition((
          ref: ayah,
          mode: anchor.mode,
        )),
      ),
    );
  }

  Future<void> _choosePage(int current) async {
    final page = await showDialog<int>(
      context: context,
      builder: (_) => _PageDialog(current: current),
    );
    if (mounted && page != null && page != current) {
      _openAt(_quran.page(page).first.ref, ReadingMode.page);
    }
  }

  Future<void> _showAyahOptions(Ayah ayah) async {
    final saved = ref.read(readingProvider).bookmarks.contains(ayah.ref);
    final action = await showModalBottomSheet<_AyahAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(title: Text(ayahLabel(_quran, ayah.ref))),
              ListTile(
                leading: Icon(
                  saved ? Icons.bookmark_remove : Icons.bookmark_add,
                ),
                title: Text(saved ? 'إزالة العلامة' : 'إضافة علامة'),
                onTap: () => Navigator.pop(context, _AyahAction.bookmark),
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('نسخ الآية'),
                onTap: () => Navigator.pop(context, _AyahAction.copy),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _AyahAction.bookmark:
        await saveReadingChange(
          context,
          ref.read(readingProvider.notifier).setBookmark(ayah.ref, !saved),
        );
      case _AyahAction.copy:
        await Clipboard.setData(ClipboardData(text: ayah.text));
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('تم نسخ الآية')));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final anchor = _anchor;
    final pageMode = anchor.mode == ReadingMode.page;
    final page = _quran.pageOf(anchor.ref);
    final surah = _quran.surah(anchor.ref.surah);
    final ayahs = pageMode ? _quran.page(page) : surah.ayahs;

    return Scaffold(
      appBar: AppBar(
        title: Text(pageMode ? 'صفحة ${arabicNumber(page)}' : surah.name),
        actions: [
          IconButton(
            tooltip: pageMode ? 'عرض السورة' : 'عرض الصفحة',
            icon: Icon(pageMode ? Icons.view_agenda_outlined : Icons.menu_book),
            onPressed: () => _openAt(
              _visibleAyah,
              pageMode ? ReadingMode.surah : ReadingMode.page,
            ),
          ),
          IconButton(
            tooltip: 'خيارات القراءة',
            icon: const Icon(Icons.text_fields),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => const _ReadingOptions(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _AyahList(
                    key: ValueKey(anchor),
                    quran: _quran,
                    ayahs: ayahs,
                    startIndex: ayahs.indexWhere(
                      (ayah) => ayah.ref == anchor.ref,
                    ),
                    onVisibleAyah: (ayah) => _visibleAyahChanged(ayah, anchor),
                    onAyahTap: _showAyahOptions,
                  ),
                ),
                if (pageMode) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'الصفحة السابقة',
                          icon: const Icon(Icons.chevron_left),
                          onPressed: page == 1
                              ? null
                              : () => _openAt(
                                  _quran.page(page - 1).first.ref,
                                  ReadingMode.page,
                                ),
                        ),
                        Flexible(
                          child: TextButton(
                            onPressed: () => _choosePage(page),
                            child: Text(
                              '${arabicNumber(page)} / ${arabicNumber(Quran.pageCount)}',
                              semanticsLabel:
                                  'انتقل إلى صفحة · ${arabicNumber(page)}',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'الصفحة التالية',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: page == Quran.pageCount
                              ? null
                              : () => _openAt(
                                  _quran.page(page + 1).first.ref,
                                  ReadingMode.page,
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _AyahAction { bookmark, copy }

class _AyahList extends ConsumerStatefulWidget {
  const _AyahList({
    super.key,
    required this.quran,
    required this.ayahs,
    required this.startIndex,
    required this.onVisibleAyah,
    required this.onAyahTap,
  });

  final Quran quran;
  final List<Ayah> ayahs;
  final int startIndex;
  final ValueChanged<AyahRef> onVisibleAyah;
  final ValueChanged<Ayah> onAyahTap;

  @override
  ConsumerState<_AyahList> createState() => _AyahListState();
}

class _AyahListState extends ConsumerState<_AyahList> {
  final _positions = ItemPositionsListener.create();
  int? _lastVisibleIndex;

  @override
  void initState() {
    super.initState();
    _positions.itemPositions.addListener(_trackPosition);
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_trackPosition);
    super.dispose();
  }

  void _trackPosition() {
    ItemPosition? first;
    for (final item in _positions.itemPositions.value) {
      // Ignore off-screen rows that were laid out for scroll caching.
      if (item.itemTrailingEdge <= 0 || item.itemLeadingEdge >= 1) continue;
      if (first == null || item.index < first.index) first = item;
    }
    if (first == null || first.index == _lastVisibleIndex) return;
    _lastVisibleIndex = first.index;
    widget.onVisibleAyah(widget.ayahs[first.index].ref);
  }

  @override
  Widget build(BuildContext context) {
    final size = ref.watch(readingProvider.select((state) => state.fontSize));
    final saved = ref.watch(readingProvider.select((state) => state.bookmarks));
    final textStyle = TextStyle(
      fontFamily: 'Amiri Quran',
      fontSize: size,
      height: 1.95,
    );
    final theme = Theme.of(context);

    return ScrollablePositionedList.builder(
      itemCount: widget.ayahs.length,
      initialScrollIndex: widget.startIndex,
      itemPositionsListener: _positions,
      itemBuilder: (context, index) {
        final ayah = widget.ayahs[index];
        final opening = ayah.opening;
        return Column(
          children: [
            if (index == 0 || ayah.ref.ayah == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          widget.quran.surah(ayah.ref.surah).name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    if (opening != null)
                      Text(
                        opening,
                        style: textStyle,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                      ),
                  ],
                ),
              ),
            Semantics(
              button: true,
              child: InkWell(
                key: ValueKey(ayah.ref),
                onTap: () => widget.onAyahTap(ayah),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'الآية ${arabicNumber(ayah.ref.ayah)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (saved.contains(ayah.ref)) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.bookmark,
                              size: 16,
                              color: theme.colorScheme.primary,
                              semanticLabel: 'علامة محفوظة',
                            ),
                          ],
                        ],
                      ),
                      Text(
                        ayah.text,
                        style: textStyle,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(indent: 18, endIndent: 18),
          ],
        );
      },
    );
  }
}

class _ReadingOptions extends ConsumerWidget {
  const _ReadingOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(readingProvider);
    final controller = ref.read(readingProvider.notifier);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('حجم الخط'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'تصغير الخط',
                    icon: const Icon(Icons.remove),
                    onPressed: state.fontSize <= ReadingState.minFontSize
                        ? null
                        : () => saveReadingChange(
                            context,
                            controller.setFontSize(state.fontSize - 2),
                          ),
                  ),
                  Text(arabicNumber(state.fontSize.round())),
                  IconButton(
                    tooltip: 'تكبير الخط',
                    icon: const Icon(Icons.add),
                    onPressed: state.fontSize >= ReadingState.maxFontSize
                        ? null
                        : () => saveReadingChange(
                            context,
                            controller.setFontSize(state.fontSize + 2),
                          ),
                  ),
                ],
              ),
            ),
            SwitchListTile(
              title: const Text('الوضع الليلي'),
              secondary: const Icon(Icons.dark_mode_outlined),
              value: state.nightMode,
              onChanged: (enabled) =>
                  saveReadingChange(context, controller.setNightMode(enabled)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageDialog extends StatefulWidget {
  const _PageDialog({required this.current});

  final int current;

  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: arabicNumber(widget.current),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _pageNumber() {
    final digits = _controller.text.trim().replaceAllMapped(
      RegExp(r'[٠-٩۰-۹]'),
      (match) {
        final digit = match[0]!.codeUnitAt(0);
        return (digit - (digit < 0x06F0 ? 0x0660 : 0x06F0)).toString();
      },
    );
    return int.tryParse(digits);
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _pageNumber());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('انتقل إلى صفحة'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.go,
          decoration: const InputDecoration(labelText: 'رقم الصفحة'),
          onFieldSubmitted: (_) => _submit(),
          validator: (_) {
            final page = _pageNumber();
            return page == null || page < 1 || page > Quran.pageCount
                ? 'أدخل رقمًا من ١ إلى ${arabicNumber(Quran.pageCount)}'
                : null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('انتقال')),
      ],
    );
  }
}
