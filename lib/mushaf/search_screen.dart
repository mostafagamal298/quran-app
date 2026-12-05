// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'quran.dart';
import 'quran_search.dart';
import 'reader_screen.dart';
import 'reading_state.dart';
import 'reading_widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.quran});

  final Quran quran;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  late final _search = QuranSearch(widget.quran);
  SearchMatches? _matches;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _searchFor(String query) {
    setState(() {
      _matches = query.trim().isEmpty ? null : _search.find(query);
    });
  }

  void _open(AyahRef ayah) {
    FocusScope.of(context).unfocus();
    ReaderScreen.open(context, widget.quran, (
      ref: ayah,
      mode: ReadingMode.surah,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('البحث')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textDirection: TextDirection.rtl,
                    textInputAction: TextInputAction.search,
                    onChanged: _searchFor,
                    decoration: InputDecoration(
                      labelText: 'ابحث في الآيات وأسماء السور',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'مسح البحث',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _controller.clear();
                                _searchFor('');
                              },
                            ),
                    ),
                  ),
                ),
                Expanded(child: _results()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results() {
    final matches = _matches;
    if (matches == null) return const SizedBox.shrink();
    if (matches.surahs.isEmpty && matches.ayahs.isEmpty) {
      return const Center(child: Text('لا توجد نتائج'));
    }

    return ListView.separated(
      key: ValueKey(_controller.text),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: matches.surahs.length + matches.ayahs.length,
      separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        if (index < matches.surahs.length) {
          final surah = matches.surahs[index];
          return ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(surah.name),
            subtitle: Text(ayahCountLabel(surah.ayahs.length)),
            onTap: () => _open(surah.ayahs.first.ref),
          );
        }

        final ayah = matches.ayahs[index - matches.surahs.length];
        return ListTile(
          title: Text(
            ayah.text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Amiri Quran',
              fontSize: 22,
              height: 1.8,
            ),
          ),
          subtitle: Text(ayahLabel(widget.quran, ayah.ref)),
          onTap: () => _open(ayah.ref),
        );
      },
    );
  }
}
