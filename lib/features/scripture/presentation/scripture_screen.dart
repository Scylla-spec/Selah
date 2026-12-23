import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';
import '../data/scripture_repository.dart';
import '../domain/bible_content.dart';
import '../domain/scripture_reference.dart';

class ScriptureScreen extends StatefulWidget {
  final String? initialTranslationId;
  final String? initialBookId;
  final int? initialChapter;

  const ScriptureScreen({
    super.key,
    this.initialTranslationId,
    this.initialBookId,
    this.initialChapter,
  });

  @override
  State<ScriptureScreen> createState() => _ScriptureScreenState();
}

class _ScriptureScreenState extends State<ScriptureScreen> {
  final _repository = ScriptureRepository();
  final _searchController = TextEditingController();
  final _passageSearchController = TextEditingController();
  final _scrollController = ScrollController(keepScrollOffset: false);
  final _focusedVerseKey = GlobalKey();
  List<BibleTranslation> _translations = [];
  List<BibleBook> _books = [];
  List<ScriptureVerse> _verses = [];
  List<ScriptureSearchResult> _searchResults = [];
  Set<String> _bookmarkedPassageIds = {};
  BibleTranslation? _translation;
  BibleBook? _book;
  int? _chapter;
  bool _loading = true;
  bool _searching = false;
  String? _error;
  String? _searchMessage;
  String? _bookmarkWarning;
  int? _focusedVerseNumber;

  @override
  void initState() {
    super.initState();
    _loadTranslations();
  }

  Future<void> _loadTranslations() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final translations = await _repository.listActiveTranslations();
      if (!mounted) return;
      final selected = translations.where(
        (item) => item.id == widget.initialTranslationId,
      );
      final translation = selected.isNotEmpty
          ? selected.first
          : translations.isEmpty
          ? null
          : translations.first;
      setState(() {
        _translations = translations;
        _translation = translation;
        _loading = false;
      });
      if (translation != null) {
        await _loadBooks(
          translation,
          targetBookId: widget.initialBookId,
          targetChapter: widget.initialChapter,
        );
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load available Bible translations.';
      });
    }
  }

  Future<void> _loadBooks(
    BibleTranslation translation, {
    String? targetBookId,
    int? targetChapter,
  }) async {
    setState(() {
      _loading = true;
      _error = null;
      _book = null;
      _chapter = null;
      _verses = [];
      _searchResults = [];
      _searchMessage = null;
      _searchController.clear();
      _passageSearchController.clear();
    });
    try {
      final books = await _repository.listBooks(translation.id);
      if (!mounted) return;
      final matchingBooks = books.where((book) => book.id == targetBookId);
      final selectedBook = matchingBooks.isEmpty ? null : matchingBooks.first;
      setState(() {
        _books = books;
        _book = selectedBook;
        _chapter =
            selectedBook != null &&
                targetChapter != null &&
                targetChapter >= 1 &&
                targetChapter <= selectedBook.chapterCount
            ? targetChapter
            : null;
        _loading = false;
      });
      if (_book != null && _chapter != null) await _loadChapter();
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load books for this translation.';
      });
    }
  }

  Future<void> _loadChapter({int? focusVerseNumber}) async {
    final translation = _translation;
    final book = _book;
    final chapter = _chapter;
    if (translation == null || book == null || chapter == null) return;

    setState(() {
      _loading = true;
      _error = null;
      _searchMessage = null;
      _bookmarkWarning = null;
      _focusedVerseNumber = focusVerseNumber;
    });
    try {
      final verses = await _repository.getChapter(
        translation: translation,
        book: book,
        chapterNumber: chapter,
      );
      if (!mounted || !_isCurrentChapter(translation, book, chapter)) return;
      if (focusVerseNumber != null &&
          !verses.any((verse) => verse.verseNumber == focusVerseNumber)) {
        setState(() {
          _verses = verses;
          _loading = false;
          _searchMessage =
              '${book.name} $chapter:$focusVerseNumber is not available.';
          _focusedVerseNumber = null;
        });
        return;
      }
      setState(() {
        _verses = verses;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final focusedContext = _focusedVerseKey.currentContext;
        if (focusVerseNumber != null && focusedContext != null) {
          Scrollable.ensureVisible(
            focusedContext,
            alignment: 0.1,
            duration: const Duration(milliseconds: 250),
          );
        } else if (_scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
      try {
        final bookmarks = await _repository.listBookmarkedPassageIds(
          verses.map((verse) => verse.id).toList(),
        );
        if (mounted && _isCurrentChapter(translation, book, chapter)) {
          setState(() => _bookmarkedPassageIds = bookmarks);
        }
      } on Object {
        if (mounted) {
          setState(
            () => _bookmarkWarning =
                'Scripture loaded, but bookmarks could not be refreshed.',
          );
        }
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this chapter.';
      });
    }
  }

  Future<void> _searchPassages() async {
    final translation = _translation;
    final query = _passageSearchController.text.trim();
    if (translation == null || query.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchMessage = null;
      _searchResults = [];
    });

    final reference = ScriptureReference.tryParse(query);
    if (reference != null) {
      final normalizedBookName = reference.bookName.toLowerCase();
      final matches = _books.where(
        (book) =>
            book.name.toLowerCase() == normalizedBookName ||
            (book.name.toLowerCase() == 'psalms' &&
                normalizedBookName == 'psalm'),
      );
      if (matches.isNotEmpty) {
        final book = matches.first;
        if (reference.chapterNumber > book.chapterCount) {
          setState(() {
            _searching = false;
            _searchMessage =
                '${book.name} has only ${book.chapterCount} chapters.';
          });
          return;
        }
        setState(() {
          _book = book;
          _chapter = reference.chapterNumber;
          _searching = false;
        });
        await _loadChapter(focusVerseNumber: reference.verseNumber ?? 1);
        return;
      }
    }

    try {
      final results = await _repository.searchPassages(
        translation: translation,
        books: _books,
        query: query,
      );
      if (!mounted || _translation?.id != translation.id) return;
      setState(() {
        _searchResults = results;
        _searching = false;
        if (results.isEmpty) _searchMessage = 'No matching verses found.';
      });
    } on Object {
      if (!mounted || _translation?.id != translation.id) return;
      setState(() {
        _searching = false;
        _searchMessage = 'Could not search Scripture. Please try again.';
      });
    }
  }

  Future<void> _openPassage(ScriptureSearchResult result) async {
    setState(() {
      _book = result.book;
      _chapter = result.verse.chapterNumber;
    });
    await _loadChapter(focusVerseNumber: result.verse.verseNumber);
  }

  bool _isCurrentChapter(
    BibleTranslation translation,
    BibleBook book,
    int chapter,
  ) {
    return _translation?.id == translation.id &&
        _book?.id == book.id &&
        _chapter == chapter;
  }

  Future<void> _toggleBookmark(ScriptureVerse verse) async {
    final wasBookmarked = _bookmarkedPassageIds.contains(verse.id);
    try {
      await _repository.setBookmarked(
        passageId: verse.id,
        bookmarked: !wasBookmarked,
      );
      if (mounted) {
        setState(() {
          if (wasBookmarked) {
            _bookmarkedPassageIds.remove(verse.id);
          } else {
            _bookmarkedPassageIds.add(verse.id);
          }
          _bookmarkWarning = null;
        });
      }
    } on Object {
      if (mounted) {
        setState(
          () => _bookmarkWarning =
              SupabaseConfig.isConfigured &&
                  Supabase.instance.client.auth.currentUser == null
              ? 'Sign in to save Scripture bookmarks.'
              : 'Could not update this bookmark. Please try again.',
        );
      }
    }
  }

  void _goBack() {
    if (_chapter != null) {
      setState(() {
        _chapter = null;
        _verses = [];
        _focusedVerseNumber = null;
        _bookmarkWarning = null;
      });
    } else if (_book != null) {
      setState(() => _book = null);
    }
  }

  Future<void> _retry() async {
    final translation = _translation;
    if (_chapter != null) {
      await _loadChapter();
    } else if (translation != null) {
      await _loadBooks(translation);
    } else {
      await _loadTranslations();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _passageSearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    final chapter = _chapter;
    final title = chapter != null && book != null
        ? '${book.name} $chapter'
        : book?.name ?? 'The Word';
    return Scaffold(
      appBar: AppBar(
        leading: book == null
            ? null
            : IconButton(
                tooltip: 'Back',
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back),
              ),
        title: Text(title),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _ErrorState(message: _error!, onRetry: _retry)
          : _translations.isEmpty
          ? const _EmptyTranslationState()
          : _buildLibrary(context),
    );
  }

  Widget _buildLibrary(BuildContext context) {
    final translation = _translation;
    if (translation == null) return const _EmptyTranslationState();

    return ListView(
      controller: _scrollController,
      key: ValueKey(
        '${translation.id}:${_book?.id ?? 'books'}:${_chapter ?? 'chapters'}',
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        DropdownButtonFormField<BibleTranslation>(
          initialValue: translation,
          decoration: const InputDecoration(labelText: 'Translation'),
          items: _translations
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text('${item.abbreviation} - ${item.name}'),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _translation = value);
              _loadBooks(value);
            }
          },
        ),
        const SizedBox(height: 8),
        Text(
          translation.attributionText ?? translation.licenceName,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: SelahColors.slate),
        ),
        const SizedBox(height: 16),
        if (_book == null) ..._buildBookList(context),
        if (_book != null && _chapter == null) ..._buildChapterList(context),
        if (_chapter != null) ..._buildChapter(context, translation),
      ],
    );
  }

  List<Widget> _buildBookList(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final books = _books
        .where((book) => book.name.toLowerCase().contains(query))
        .toList();
    return [
      TextField(
        controller: _searchController,
        decoration: const InputDecoration(
          hintText: 'Search books',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _passageSearchController,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search verse text or reference',
          helperText: 'Try “John 3:16” or a phrase',
          prefixIcon: const Icon(Icons.menu_book),
          suffixIcon: IconButton(
            tooltip: 'Search Scripture',
            onPressed: _searching ? null : _searchPassages,
            icon: const Icon(Icons.search),
          ),
        ),
        onSubmitted: (_) => _searchPassages(),
      ),
      if (_searching)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (_searchMessage != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(_searchMessage!),
        ),
      ..._searchResults.map((result) {
        final verse = result.verse;
        return Card(
          child: ListTile(
            title: Text(verse.reference),
            subtitle: Text(
              verse.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openPassage(result),
          ),
        );
      }),
      if (_searchResults.isNotEmpty) const SizedBox(height: 12),
      if (books.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No books match that search.'),
        ),
      ...books.map(
        (book) => Card(
          child: ListTile(
            title: Text(book.name),
            subtitle: Text('${book.chapterCount} chapters'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _book = book),
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildChapterList(BuildContext context) {
    final book = _book!;
    return [
      Text(
        book.testament,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: SelahColors.slate),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var chapter = 1; chapter <= book.chapterCount; chapter++)
            ActionChip(
              label: Text('$chapter'),
              onPressed: () {
                setState(() {
                  _chapter = chapter;
                  _focusedVerseNumber = null;
                });
                _loadChapter();
              },
            ),
        ],
      ),
    ];
  }

  List<Widget> _buildChapter(
    BuildContext context,
    BibleTranslation translation,
  ) {
    if (_loading) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (_error != null) {
      return [_ErrorState(message: _error!, onRetry: _retry)];
    }
    if (_verses.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(16),
          child: Text('No verses are available for this chapter yet.'),
        ),
      ];
    }

    return [
      Text(
        '${translation.abbreviation} - ${translation.name}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (translation.attributionText != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            translation.attributionText!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: SelahColors.slate),
          ),
        ),
      if (_bookmarkWarning != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _bookmarkWarning!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (_searchMessage != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _searchMessage!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ..._verses.map((verse) {
        final isBookmarked = _bookmarkedPassageIds.contains(verse.id);
        return Card(
          key: verse.verseNumber == _focusedVerseNumber
              ? _focusedVerseKey
              : null,
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${verse.verseNumber}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: SelahColors.forest,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(child: Text(verse.text)),
                IconButton(
                  tooltip: isBookmarked ? 'Remove bookmark' : 'Bookmark verse',
                  onPressed: () => _toggleBookmark(verse),
                  icon: Icon(
                    isBookmarked ? Icons.bookmark : Icons.bookmark_outline,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }
}

class _EmptyTranslationState extends StatelessWidget {
  const _EmptyTranslationState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No active Bible translation is configured yet. A licensed or approved text source must be added before the reader can display Scripture.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
