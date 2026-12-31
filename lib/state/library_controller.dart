import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/storage/library_scanner.dart';
import 'app_providers.dart';

class LibraryState {
  const LibraryState({
    this.items = const <LibraryMediaItem>[],
    this.category = LibraryCategory.all,
    this.sortMode = LibrarySortMode.newest,
    this.searchQuery = '',
    this.selectedIds = const <String>{},
    this.isSelectMode = false,
    this.isLoading = false,
    this.statusMessage,
  });

  final List<LibraryMediaItem> items;
  final LibraryCategory category;
  final LibrarySortMode sortMode;
  final String searchQuery;
  final Set<String> selectedIds;
  final bool isSelectMode;
  final bool isLoading;
  final String? statusMessage;

  int get totalBytes => items.fold<int>(0, (sum, i) => sum + i.sizeBytes);

  List<LibraryMediaItem> get visibleItems {
    final q = searchQuery.trim().toLowerCase();
    final filtered = items.where((item) {
      final catOk = switch (category) {
        LibraryCategory.all => true,
        LibraryCategory.downloads => !item.isClip && !item.isAudio,
        LibraryCategory.clips => item.isClip,
        LibraryCategory.audio => item.isAudio,
      };
      final qOk = q.isEmpty || item.name.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();
    switch (sortMode) {
      case LibrarySortMode.newest:
        filtered.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      case LibrarySortMode.oldest:
        filtered.sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
      case LibrarySortMode.largest:
        filtered.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
      case LibrarySortMode.name:
        filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return filtered;
  }

  LibraryState copyWith({
    List<LibraryMediaItem>? items,
    LibraryCategory? category,
    LibrarySortMode? sortMode,
    String? searchQuery,
    Set<String>? selectedIds,
    bool? isSelectMode,
    bool? isLoading,
    String? statusMessage,
  }) =>
      LibraryState(
        items: items ?? this.items,
        category: category ?? this.category,
        sortMode: sortMode ?? this.sortMode,
        searchQuery: searchQuery ?? this.searchQuery,
        selectedIds: selectedIds ?? this.selectedIds,
        isSelectMode: isSelectMode ?? this.isSelectMode,
        isLoading: isLoading ?? this.isLoading,
        statusMessage: statusMessage ?? this.statusMessage,
      );
}

class LibraryController extends Notifier<LibraryState> {
  @override
  LibraryState build() => const LibraryState();

  Future<void> scanLibrary() async {
    state = state.copyWith(isLoading: true);
    try {
      final items = await ref.read(libraryScannerProvider).scanAll();
      state = state.copyWith(
        items: items,
        isLoading: false,
        statusMessage: 'Loaded ${items.length} media file(s).',
      );
    } catch (_) {
      state = state.copyWith(isLoading: false, statusMessage: 'Unable to scan library folder.');
    }
  }

  void setCategory(LibraryCategory cat) => state = state.copyWith(category: cat);
  void setSortMode(LibrarySortMode mode) => state = state.copyWith(sortMode: mode);
  void setSearchQuery(String query) => state = state.copyWith(searchQuery: query);

  void toggleSelectMode() => state = state.copyWith(
        isSelectMode: !state.isSelectMode,
        selectedIds: const <String>{},
      );

  void toggleItemSelected(String id) {
    final next = Set<String>.from(state.selectedIds);
    if (!next.add(id)) next.remove(id);
    state = state.copyWith(selectedIds: next);
  }

  Future<void> openFile(String path, {required bool isAudio}) async {
    final mime = isAudio ? 'audio/*' : 'video/*';
    final ok = await ref.read(engineRuntimeProvider).openSystemFile(path, mime);
    if (!ok) {
      state = state.copyWith(statusMessage: 'No compatible app found to open this file.');
    }
  }

  Future<void> openDownloadsFolder() async {
    final dir = await ref.read(storagePathsProvider).downloadsDir();
    await ref.read(engineRuntimeProvider).openSystemFile(dir.path, 'resource/folder');
  }

  Future<void> shareSelected() async {
    final paths = state.items.where((i) => state.selectedIds.contains(i.id)).map((i) => XFile(i.path)).toList();
    if (paths.isEmpty) {
      state = state.copyWith(statusMessage: 'Select files to share first.');
      return;
    }
    await SharePlus.instance.share(ShareParams(files: paths));
  }

  Future<void> shareAllClips() async {
    final paths = state.items.where((i) => i.isClip).map((i) => XFile(i.path)).toList();
    if (paths.isEmpty) {
      state = state.copyWith(statusMessage: 'No exported clips to share yet.');
      return;
    }
    await SharePlus.instance.share(ShareParams(files: paths));
  }

  Future<void> copySidecarMeta(LibraryMediaItem item) async {
    final text = '${item.socialCaption ?? item.name}\n\n${item.socialHashtags.join(' ')}'.trim();
    await Clipboard.setData(ClipboardData(text: text));
    state = state.copyWith(statusMessage: 'Copied caption & hashtags.');
  }

  Future<void> deleteItems(Iterable<String> ids) async {
    final targets = state.items.where((i) => ids.contains(i.id)).toList();
    for (final item in targets) {
      await ref.read(libraryScannerProvider).deleteWithSidecars(item);
    }
    await scanLibrary();
    state = state.copyWith(
      selectedIds: const <String>{},
      isSelectMode: false,
      statusMessage: 'Deleted ${targets.length} item(s).',
    );
  }
}

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);
