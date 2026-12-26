import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/absorbing_repair.dart';
import '../services/api_service.dart';
import '../services/book_search_index.dart';
import '../services/download_service.dart';
import '../widgets/repair_dialogs.dart';

/// Settings > Advanced > Library & Absorbing repair.
///
/// Holds the three repair tiers:
/// 1. Stale (server-404) Absorbing entries: migrate old progress to a valid
///    same-book item and remove the old card (or remove the card only).
/// 2. Forced rescan of the current library / a single book (ABS admin).
/// 3. Rebuild a book's audio list the ABS way (ABS admin, destructive):
///    delete item keeping files -> force scan -> wait for new item -> migrate.
class AbsorbingRepairScreen extends StatefulWidget {
  const AbsorbingRepairScreen({super.key});

  @override
  State<AbsorbingRepairScreen> createState() => _AbsorbingRepairScreenState();
}

class _AbsorbingRepairScreenState extends State<AbsorbingRepairScreen> {
  bool _scanning = false;
  bool _scanned = false;
  bool _scanFailed = false;
  bool _busy = false;
  bool _scanAbsorbingBusy = false;
  bool _scanBookBusy = false;
  bool _rebuilding = false;
  List<MissingAbsorbingEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    // Scanning is explicit: the user taps the scan button instead of the
    // screen firing a server probe as soon as it opens.
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final cs = Theme.of(context).colorScheme;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? cs.errorContainer : null,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
    ));
  }

  bool _blockedByActiveDownload(Iterable<String> itemIds) {
    if (!itemIds.any(DownloadService().isDownloadInProgress)) return false;
    _toast(AppLocalizations.of(context)!.repairDownloadInProgress,
        error: true);
    return true;
  }

  String _extrasSummary(
    AppLocalizations l,
    RepairMigrationExtras extras,
  ) {    return <String>[
      if (extras.bookmarks > 0) l.repairExtraBookmarks(extras.bookmarks),
      if (extras.ebookProgress) l.repairExtraEbookProgress,
      if (extras.ebookAnnotations > 0)
        l.repairExtraEbookAnnotations(extras.ebookAnnotations),
      if (extras.download) l.repairExtraDownload,
    ].join(' · ');
  }

  String _titleOf(Map<String, dynamic>? item) {
    final raw =
        ((item?['media'] as Map?)?['metadata'] as Map?)?['title']?.toString() ??
            '';
    final t = raw.trim();
    return t.isEmpty
        ? (AppLocalizations.of(context)?.repairUnknownBook ?? 'Unknown book')
        : t;
  }

  Future<void> _scan() async {
    if (_scanning) return;
    final auth = context.read<AuthProvider>();
    final lib = context.read<LibraryProvider>();
    setState(() {
      _scanning = true;
      _scanned = true;
      _scanFailed = false;
    });
    if (auth.apiService == null || lib.isOffline) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanFailed = true;
        _entries = const [];
      });
      return;
    }
    try {
      final result = await lib.scanMissingAbsorbingEntries();
      if (!mounted) return;
      setState(() {
        _entries = result;
        _scanning = false;
      });
    } catch (e) {
      if (!mounted) return;
      debugLogRepair('scan failed: $e');
      setState(() {
        _scanning = false;
        _scanFailed = true;
      });
    }
  }

  Future<void> _migrateEntry(
    MissingAbsorbingEntry entry,
    RepairBookCandidate candidate,
  ) async {
    if (_busy) return;
    if (_blockedByActiveDownload([entry.oldId, candidate.id])) return;
    final l = AppLocalizations.of(context)!;
    final lib = context.read<LibraryProvider>();
    final nav = Navigator.of(context, rootNavigator: true);
    setState(() => _busy = true);
    final progress = ValueNotifier<String>(l.repairMigrating);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: progress,
                  builder: (_, v, __) => Text(v),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    try {
      final result = await lib.migrateMissingEntry(entry, candidate);
      final migration = result.position;
      if (nav.canPop()) nav.pop();
      if (!mounted) return;
      final extras = _extrasSummary(l, result.extras);
      final base =
          '${l.repairMigratedToast(candidate.title)} · '
          '${l.repairMigratedMapped(formatRepairDuration(migration.currentTime), formatRepairDuration(migration.oldTime))}';
      _toast(extras.isEmpty ? base : '$base · $extras');
      _entries = _entries.where((e) => e.oldId != entry.oldId).toList();
    } catch (e) {
      if (nav.canPop()) nav.pop();
      debugLogRepair('migrate failed: $e');
      _toast(l.repairRebuildFailed('$e'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _scan();
  }

  Future<void> _removeEntry(MissingAbsorbingEntry entry) async {
    if (_busy) return;
    final l = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.repairRemoveCardOnly),
        content: Text(l.repairRemoveConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<LibraryProvider>().removeMissingEntry(entry.oldId);
      if (!mounted) return;
      _entries = _entries.where((e) => e.oldId != entry.oldId).toList();
      _toast(l.repairRemovedToast);
    } catch (e) {
      debugLogRepair('remove failed: $e');
      _toast(l.repairRebuildFailed('$e'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEntryDialog(MissingAbsorbingEntry entry) async {
    if (_busy) return;
    final action = await showMissingEntryRepairDialog(context, entry);
    if (action == null || !mounted) return;
    if (action.kind == RepairMissingActionKind.migrate &&
        action.candidate != null) {
      final confirmed = await confirmRepairCandidateMigration(
        context,
        entry: entry,
        candidate: action.candidate!,
      );
      if (!confirmed || !mounted) return;
      await _migrateEntry(entry, action.candidate!);
    } else if (action.kind == RepairMissingActionKind.removeOnly) {
      await _removeEntry(entry);
    }
  }

  Future<void> _scanAbsorbingItems() async {
    if (_busy || _rebuilding || _scanning) return;
    final l = AppLocalizations.of(context)!;
    final api = context.read<AuthProvider>().apiService;
    final lib = context.read<LibraryProvider>();
    if (api == null) return;
    if (lib.isOffline) {
      _toast(l.repairScanAbsorbingFailed, error: true);
      return;
    }
    final ids =
        lib.absorbingBookIds.where((k) => k.length <= 36).toSet().toList();
    if (ids.isEmpty) {
      _toast(l.repairScanAbsorbingEmpty, error: true);
      return;
    }
    setState(() {
      _busy = true;
      _scanAbsorbingBusy = true;
    });
    try {
      final sw = Stopwatch()..start();
      // Official batch endpoint: one request queues every scan on the server
      // and answers 200 immediately, instead of N parallel item scans that
      // each block until their scan finishes. Fall back to per-item scans if
      // the batch call is rejected (e.g. every id vanished server-side).
      var ok = 0;
      final batchOk = await api.batchScanItems(ids);
      if (batchOk) {
        ok = ids.length;
      } else {
        final results = await Future.wait([
          for (final id in ids)
            api.scanItem(id, force: true).catchError((Object _) => false),
        ]);
        ok = results.where((r) => r).length;
      }
      debugLogRepair(
        'scan: requested ${ids.length} Absorbing item(s) via '
        '${batchOk ? 'batch' : 'per-item'} in ${sw.elapsedMilliseconds}ms',
      );
      final failed = ids.length - ok;
      if (!mounted) return;
      if (failed == 0) {
        _toast(l.repairScanAbsorbingStarted(ok));
      } else if (ok > 0) {
        _toast(l.repairScanAbsorbingPartial(failed, ok), error: true);
      } else {
        _toast(l.repairScanAbsorbingFailed, error: true);
      }
      if (ok > 0) unawaited(_scan());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _scanAbsorbingBusy = false;
        });
      }
    }
  }

  Future<void> _pickAndScanBook() async {
    if (_busy || _rebuilding) return;
    final l = AppLocalizations.of(context)!;
    final api = context.read<AuthProvider>().apiService;
    final lib = context.read<LibraryProvider>();
    final libraryId = lib.selectedLibraryId;
    if (api == null) return;
    if (libraryId == null || libraryId.isEmpty) {
      _toast(l.repairNoLibrary, error: true);
      return;
    }
    if (lib.isOffline) {
      _toast(l.repairScanBookFailed, error: true);
      return;
    }
    final picked = await showRepairBookPicker(
      context,
      api,
      libraryId,
      pinnedItems: lib.absorbingBookItemsForPicker(libraryId: libraryId),
    );
    if (picked == null || !mounted) return;
    final id = picked['id'] as String?;
    if (id == null || id.isEmpty) return;
    final title = _titleOf(picked);
    if (_blockedByActiveDownload([id])) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.repairScanBookConfirmTitle(title)),
        content: Text(l.repairScanBookConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.ok),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _scanBookBusy = true;
    });
    try {
      final ok = await api.scanItem(id, force: true);
      if (!mounted) return;
      _toast(ok ? l.repairScanBookStarted(title) : l.repairScanBookFailed,
          error: !ok);
      if (ok) unawaited(_scan());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _scanBookBusy = false;
        });
      }
    }
  }

  Future<void> _pickAndRebuild() async {
    if (_busy || _rebuilding) return;
    final l = AppLocalizations.of(context)!;
    final api = context.read<AuthProvider>().apiService;
    final lib = context.read<LibraryProvider>();
    final libraryId = lib.selectedLibraryId;
    if (api == null) return;
    if (libraryId == null || libraryId.isEmpty) {
      _toast(l.repairNoLibrary, error: true);
      return;
    }
    final picked = await showRepairBookPicker(
      context,
      api,
      libraryId,
      pinnedItems: lib.absorbingBookItemsForPicker(libraryId: libraryId),
    );
    if (picked == null || !mounted) return;
    final id = picked['id'] as String?;
    if (id == null || id.isEmpty) return;
    final title = _titleOf(picked);
    if (_blockedByActiveDownload([id])) return;
    final pickedTracks =
        ((picked['media'] as Map?)?['numAudioFiles'] as num?)?.toInt() ?? 0;

    // expanded=0 keeps audioFiles (inode/path matching needs them) while
    // dropping the duplicated multi-MB media.tracks list, roughly halving the
    // payload. Kick the fetch off right away so it overlaps the dialog.
    setState(() => _rebuilding = true);
    final sw = Stopwatch()..start();
    // A cached copy that still matches the shelf item's updatedAt is byte-for-
    // byte the same item, so the multi-MB download can be skipped entirely.
    Map<String, dynamic>? cachedItem;
    try {
      final pickedUpdatedAt = (picked['updatedAt'] as num?)?.toInt();
      final cached = await api.getCachedLibraryItem(id);
      if (cached != null &&
          pickedUpdatedAt != null &&
          (cached['updatedAt'] as num?)?.toInt() == pickedUpdatedAt &&
          repairAudioTracksOf(cached).isNotEmpty) {
        cachedItem = cached;
      }
    } catch (_) {}
    if (cachedItem != null) {
      debugLogRepair(
        'rebuild: using cached item $id (updatedAt matches, no item GET)',
      );
    } else {
      debugLogRepair('rebuild: fetching item $id (light)...');
    }
    final fullFuture = cachedItem != null
        ? Future<Map<String, dynamic>?>.value(cachedItem)
        : api.getLibraryItem(id, expanded: false).catchError((Object _) => null);
    final ok1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => _RebuildConfirmDialog(
        title: title,
        itemId: id,
        fallbackTracks: pickedTracks,
        fullFuture: fullFuture,
      ),
    );
    Map<String, dynamic>? full;
    if (ok1 == true && mounted) {
      try {
        full = await fullFuture;
      } catch (_) {}
    }
    if (!mounted) return;
    if (ok1 != true) {
      setState(() => _rebuilding = false);
      return;
    }
    if (full == null) {
      setState(() => _rebuilding = false);
      _toast(l.repairRebuildFailed('404'), error: true);
      return;
    }
    debugLogRepair(
      'rebuild: item loaded in ${sw.elapsedMilliseconds}ms '
      '(${repairAudioTracksOf(full).length} tracks)',
    );
    try {
      await _confirmAndRebuild(full);
    } finally {
      if (mounted) setState(() => _rebuilding = false);
    }
  }

  Future<void> _confirmAndRebuild(Map<String, dynamic> full) async {
    final l = AppLocalizations.of(context)!;
    final title = _titleOf(full);
    final inPlaceInos = repairInPlaceInos(full);
    if (inPlaceInos == null) {
      await _showRebuildUnavailableHint();
      return;
    }
    final dups = findDuplicateAudioTracks(full);
    final ok2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.repairRebuildInPlaceConfirmAgainTitle),
        content: Text(
          '${l.repairRebuildInPlaceConfirmAgainBody}\n\n'
          '${l.repairRebuildDuplicateFound(dups.extraTracks, dups.duplicateGroups)}\n'
          '${l.repairItemIdLabel}: ${full['id']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.repairRebuildInPlaceButton),
          ),
        ],
      ),
    );
    if (ok2 != true || !mounted) return;
    await _runInPlaceRebuild(full, title, inPlaceInos);
  }

  Future<void> _showRebuildUnavailableHint() async {
    final l = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.repairRebuildUnavailableTitle),
        content: Text(l.repairRebuildUnavailableBody),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l.repairClose),
          ),
        ],
      ),
    );
  }

  Future<void> _runInPlaceRebuild(
    Map<String, dynamic> full,
    String title,
    List<String> uniqueInos,
  ) async {
    if (_busy) return;
    final l = AppLocalizations.of(context)!;
    final lib = context.read<LibraryProvider>();
    final oldId = full['id'] as String? ?? '';
    if (oldId.isEmpty) return;
    if (_blockedByActiveDownload([oldId])) return;
    final sw = Stopwatch()..start();
    setState(() => _busy = true);
    debugLogRepair(
      'rebuild in place: start $oldId '
      '(${repairAudioTracksOf(full).length} -> ${uniqueInos.length} tracks)',
    );

    final step = ValueNotifier<String>(l.repairRebuildStepInPlace);
    final nav = Navigator.of(context, rootNavigator: true);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: step,
                  builder: (_, v, __) => Text(v),
                ),
              ),
            ],
          ),
        ),
      ),
    ));

    Map<String, dynamic>? fresh;
    String? errorText;
    try {
      fresh = await lib.repairDuplicateTracksInPlace(
        oldId,
        full,
        uniqueInos,
        onStep: (s) {
          step.value = s == 'scan'
              ? l.repairRebuildStepInPlaceScan
              : l.repairRebuildStepInPlace;
        },
      );
    } catch (e) {
      debugLogRepair('rebuild in place failed: $e');
      errorText = l.repairRebuildFailed('$e');
    }

    if (nav.canPop()) nav.pop();
    if (!mounted) return;
    setState(() => _busy = false);
    debugLogRepair(
        'rebuild in place done in ${sw.elapsedMilliseconds}ms '
        '(ok=${fresh != null})');

    if (fresh != null) {
      final tracks = repairAudioTracksOf(fresh).length;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.repairRebuildSuccessTitle),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text('${l.repairItemIdLabel}: $oldId'),
                const SizedBox(height: 8),
                Text(l.repairRebuildInPlaceSuccessBody(tracks)),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l.repairClose),
            ),
          ],
        ),
      );
    } else if (errorText != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.repairRebuildSection),
          content: Text(errorText!),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l.repairClose),
            ),
          ],
        ),
      );
    }
    if (mounted) unawaited(_scan());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final api = auth.apiService;
    // Groups 2 & 3 need an ABS admin account (the ABS root / super-admin
    // account counts as an admin too). BookOrbit and normal users get the
    // same cards greyed out with a lock notice instead.
    final isAbsAdmin = api != null && !api.isBookOrbit && auth.isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.repairTitle),
        actions: [
          IconButton(
            tooltip: l.repairCheckNow,
            onPressed: _scanning || _busy ? null : _scan,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _scan,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(
              l.repairScreenIntro,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            _buildAbsorbingSection(context),
            const SizedBox(height: 14),
            if (isAbsAdmin)
              ..._buildAdminSections(context)
            else ...[
              // Compact lock notice: the greyed cards right below already carry
              // the section titles, so repeating one here would duplicate it.
              _card(
                context,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: cs.onSurface.withValues(alpha: 0.06),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.lock_outline_rounded,
                            size: 19, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Text(
                            l.repairAdminOnlyHint,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ..._buildAdminSections(context, locked: true),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, {required List<Widget> children}) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    Color? iconColor,
  }) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor ?? cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAbsorbingSection(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          context,
          children: [
            _sectionHeader(
              context,
              icon: Icons.playlist_remove_rounded,
              title: l.repairAbsorbingSection,
            ),
            Text(
              l.repairAbsorbingDesc,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: _scanning || _busy ? null : _scan,
                icon: _scanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search_rounded, size: 18),
                label: Text(_scanning ? l.repairScanning : l.repairCheckNow),
              ),
            ),
          ],
        ),
        if (!_scanning) ...[
          const SizedBox(height: 10),
          if (!_scanned)
            _card(
              context,
              children: [
                Row(
                  children: [
                    Icon(Icons.search_rounded,
                        size: 20, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.repairNotScannedHint,
                        style: tt.bodyMedium
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            )
          else if (_scanFailed)
            _card(
              context,
              children: [
                Row(
                  children: [
                    Icon(Icons.error_outline_rounded, size: 20, color: cs.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.repairScanFailed,
                        style: tt.bodyMedium?.copyWith(color: cs.error),
                      ),
                    ),
                  ],
                ),
              ],
            )
          else if (_entries.isEmpty)
            _card(
              context,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle_outline_rounded,
                        size: 20, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.repairNoMissing, style: tt.bodyMedium),
                    ),
                  ],
                ),
              ],
            )
          else
            for (final entry in _entries) ...[
              _entryCard(context, entry),
              const SizedBox(height: 10),
            ],
        ],
      ],
    );
  }

  Widget _entryCard(BuildContext context, MissingAbsorbingEntry entry) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final title = _titleOf(entry.oldItem).trim();
    final candidates = entry.candidates;
    return _card(
      context,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? l.repairUnknownBook : title,
                    style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (entry.subtitle.trim().isNotEmpty)
                    Text(
                      entry.subtitle.trim(),
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  if (entry.author.trim().isNotEmpty)
                    Text(
                      entry.author.trim(),
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: cs.errorContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l.repairMissingBadge,
                style: tt.labelSmall?.copyWith(color: cs.onErrorContainer),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (entry.oldTrackCount > 0)
              l.repairOldTracks(entry.oldTrackCount),
            if (entry.duration > 0)
              l.repairProgressAt(
                formatRepairDuration(entry.currentTime),
                formatRepairDuration(entry.duration),
              ),
            '${l.repairOldItemIdLabel}: ${entry.oldId}',
          ].join(' · '),
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        if (candidates.isEmpty) ...[
          Text(
            l.repairNoCandidateHint,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
        ] else ...[
          Text(
            candidates.length > 1
                ? l.repairMultiCandidateHint(candidates.length)
                : l.repairNewCandidate,
            style: tt.labelMedium?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          for (final c in candidates)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.subdirectory_arrow_right_rounded,
                      size: 16, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title.trim().isEmpty
                              ? l.repairUnknownBook
                              : c.title.trim(),
                          style: tt.bodyMedium,
                        ),
                        Text(
                          [
                            c.matchKind == BookMatchKind.path
                                ? l.repairMatchByPath
                                : l.repairMatchByTitleAuthor,
                            if (c.author.trim().isNotEmpty) c.author.trim(),
                            l.repairTrackCount(c.trackCount),
                            if (c.duplicates.hasDuplicates)
                              l.repairDuplicateCount(c.duplicates.duplicateGroups),
                          ].join(' · '),
                          style: tt.bodySmall?.copyWith(
                            color: c.duplicates.hasDuplicates
                                ? cs.error
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (candidates.isNotEmpty)
              FilledButton.icon(
                onPressed: _busy ? null : () => _openEntryDialog(entry),
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: Text(l.repairMigrateButton),
              ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _removeEntry(entry),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l.repairRemoveCardOnly),
              style: OutlinedButton.styleFrom(foregroundColor: cs.error),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildAdminSections(
    BuildContext context, {
    bool locked = false,
  }) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Widget gate(Widget child) => locked
        ? IgnorePointer(child: Opacity(opacity: 0.45, child: child))
        : child;
    return [
      gate(_card(
        context,
        children: [
          _sectionHeader(
            context,
            icon: Icons.refresh_rounded,
            title: l.repairAdminSection,
          ),
          Text(
            l.repairScanLibrarySubtitle,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: locked || _busy || _rebuilding || _scanning
                      ? null
                      : _scanAbsorbingItems,
                  icon: _scanAbsorbingBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.playlist_play_rounded, size: 18),
                  label: Text(
                    l.repairScanAbsorbingTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: locked || _busy || _rebuilding || _scanning
                      ? null
                      : _pickAndScanBook,
                  icon: _scanBookBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.menu_book_rounded, size: 18),
                  label: Text(
                    l.repairScanBookTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      )),
      const SizedBox(height: 14),
      gate(_card(
        context,
        children: [
          _sectionHeader(
            context,
            icon: Icons.warning_amber_rounded,
            title: l.repairRebuildSection,
            iconColor: cs.error,
          ),
          Text(
            l.repairRebuildDesc,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
              ),
              onPressed: locked || _busy || _rebuilding
                  ? null
                  : _pickAndRebuild,
              icon: _rebuilding
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.build_circle_outlined, size: 18),
              label: Text(
                _rebuilding ? l.repairPickLoading : l.repairRebuildPick,
              ),
            ),
          ),
        ],
      )),
    ];
  }
}


/// Searchable bottom sheet listing the current library's books.
///
/// Books currently in Absorbing ([pinnedItems]) come first from local cache so
/// they paint immediately; the rest of the library comes from the persisted
/// local search index when available, else from paged server reads loaded on
/// demand instead of walking the whole catalog up front. Search filters the
/// local index when present, otherwise debounces against the server search.
Future<Map<String, dynamic>?> showRepairBookPicker(
  BuildContext context,
  ApiService api,
  String libraryId, {
  List<Map<String, dynamic>> pinnedItems = const [],
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => _RepairBookPickerSheet(
      api: api,
      libraryId: libraryId,
      pinnedItems: pinnedItems,
    ),
  );
}

enum _PickerStatus { loading, loadMore, failed }

class _RepairBookPickerSheet extends StatefulWidget {
  final ApiService api;
  final String libraryId;
  final List<Map<String, dynamic>> pinnedItems;
  const _RepairBookPickerSheet({
    required this.api,
    required this.libraryId,
    this.pinnedItems = const [],
  });

  @override
  State<_RepairBookPickerSheet> createState() => _RepairBookPickerSheetState();
}

class _RepairBookPickerSheetState extends State<_RepairBookPickerSheet> {
  static const _pageSize = 20;

  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  int _searchToken = 0;

  List<Map<String, dynamic>> _pinned = const [];
  Set<String> _pinnedIdSet = const {};
  List<Map<String, dynamic>> _others = const [];
  bool _indexReady = false;
  bool _initialLoading = true;
  bool _initialFailed = false;
  bool _hasMore = false;
  bool _loadingMore = false;
  int _nextPage = 0;
  String _query = '';
  bool _searching = false;
  bool _searchFailed = false;
  List<Map<String, dynamic>>? _remoteHits;

  @override
  void initState() {
    super.initState();
    _pinned = _booksOnly(widget.pinnedItems);
    _pinnedIdSet = {
      for (final it in _pinned)
        if (it['id'] is String) it['id'] as String,
    };
    unawaited(_init());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  static bool _isBook(Map<String, dynamic> it) {
    final type = it['mediaType'] as String? ?? 'book';
    if (type == 'podcast') return false;
    final media = it['media'];
    return media is Map && media['metadata'] is Map;
  }

  static List<Map<String, dynamic>> _booksOnly(
      Iterable<Map<String, dynamic>> items) {
    return [
      for (final it in items)
        if (_isBook(it)) it,
    ];
  }

  static String _title(Map<String, dynamic> it) =>
      ((it['media'] as Map?)?['metadata'] as Map?)?['title']
          ?.toString()
          .trim() ??
      '';

  static String _author(Map<String, dynamic> it) {
    final meta = (it['media'] as Map?)?['metadata'] as Map?;
    final a = meta?['authorName']?.toString().trim() ?? '';
    if (a.isNotEmpty) return a;
    final authors = meta?['authors'];
    if (authors is List) {
      final names = authors
          .whereType<Map>()
          .map((e) => e['name']?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      return names.join(', ');
    }
    return '';
  }

  Future<void> _init() async {
    final index = BookSearchIndex();
    // A truncated persisted index (a page failed when it was built) is not a
    // complete library view: fall through to paged loading so the picker can
    // still reach books missing from the index.
    var ready = index.isReady(widget.libraryId) &&
        !index.isTruncated(widget.libraryId);
    if (!ready) {
      try {
        ready = await index.loadPersistedOnly(widget.libraryId) &&
            !index.isTruncated(widget.libraryId);
      } catch (_) {
        ready = false;
      }
    }
    if (!mounted) return;
    if (ready) {
      final items = _booksOnly(index.itemsOf(widget.libraryId));
      items.sort(
        (a, b) => _title(a).toLowerCase().compareTo(_title(b).toLowerCase()),
      );
      setState(() {
        _indexReady = true;
        _others = items;
        _initialLoading = false;
        _hasMore = false;
      });
      return;
    }
    await _loadPage(reset: true);
  }

  Future<void> _loadPage({bool reset = false}) async {
    if (!reset && (_loadingMore || !_hasMore)) return;
    if (reset) {
      setState(() {
        _initialLoading = true;
        _initialFailed = false;
      });
    } else {
      setState(() => _loadingMore = true);
    }
    final page = reset ? 0 : _nextPage;
    try {
      final data = await widget.api.getLibraryItems(
        widget.libraryId,
        page: page,
        limit: _pageSize,
        sort: 'media.metadata.title',
        desc: 0,
      );
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _initialLoading = false;
          _loadingMore = false;
          if (reset && _others.isEmpty) _initialFailed = true;
        });
        return;
      }
      final raw = (data['results'] as List? ?? const [])
          .whereType<Map<String, dynamic>>();
      final pageItems = _booksOnly(raw);
      final total = (data['total'] as num?)?.toInt() ?? 0;
      setState(() {
        if (reset) {
          _others = pageItems;
          _nextPage = 1;
        } else {
          final seen = _others.map((e) => e['id']).toSet();
          _others = [
            ..._others,
            ...pageItems.where((e) => seen.add(e['id'])),
          ];
          _nextPage = page + 1;
        }
        _initialLoading = false;
        _loadingMore = false;
        _hasMore = pageItems.isNotEmpty &&
            (total <= 0
                ? pageItems.length >= _pageSize
                : _others.length < total);
      });
    } catch (e) {
      debugLogRepair('picker page load failed: $e');
      if (!mounted) return;
      setState(() {
        _initialLoading = false;
        _loadingMore = false;
        if (reset && _others.isEmpty) _initialFailed = true;
      });
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      _searchToken++;
      setState(() {
        _query = '';
        _searching = false;
        _searchFailed = false;
        _remoteHits = null;
      });
      return;
    }
    if (_indexReady) {
      setState(() {
        _query = q;
        _searching = false;
        _searchFailed = false;
      });
      return;
    }
    setState(() {
      _query = q;
      _searching = true;
      _searchFailed = false;
      _remoteHits = null;
    });
    _debounce = Timer(const Duration(milliseconds: 320), () {
      unawaited(_searchServer(q));
    });
  }

  Future<void> _searchServer(String q) async {
    final token = ++_searchToken;
    try {
      final data = await widget.api.getLibraryItems(
        widget.libraryId,
        page: 0,
        limit: 40,
        sort: 'media.metadata.title',
        desc: 0,
        search: q,
      );
      if (!mounted || token != _searchToken) return;
      if (_search.text.trim() != q) return;
      if (data == null) {
        setState(() {
          _searching = false;
          _searchFailed = true;
          _remoteHits = null;
        });
        return;
      }
      final hits = _booksOnly((data['results'] as List? ?? const [])
          .whereType<Map<String, dynamic>>());
      setState(() {
        _searching = false;
        _searchFailed = false;
        _remoteHits = hits;
      });
    } catch (e) {
      debugLogRepair('picker search failed: $e');
      if (!mounted || token != _searchToken) return;
      setState(() {
        _searching = false;
        _searchFailed = true;
        _remoteHits = null;
      });
    }
  }

  Widget _statusTile(BuildContext context, _PickerStatus status) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (status == _PickerStatus.failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.repairPickLoadFailed, style: tt.bodyMedium),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                if (_query.trim().isNotEmpty) {
                  setState(() {
                    _searching = true;
                    _searchFailed = false;
                  });
                  unawaited(_searchServer(_query.trim()));
                } else {
                  unawaited(_loadPage(reset: _others.isEmpty));
                }
              },
              child: Text(l.retry),
            ),
          ],
        ),
      );
    }
    if (status == _PickerStatus.loadMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: TextButton(
            onPressed: () => unawaited(_loadPage()),
            child: Text(l.more),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: cs.primary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final q = _query.trim().toLowerCase();

    bool matches(Map<String, dynamic> it) {
      if (q.isEmpty) return true;
      final hay = '${_title(it)} ${_author(it)}'.toLowerCase();
      return hay.contains(q);
    }

    final pinnedFiltered = _pinned.where(matches).toList();
    List<Map<String, dynamic>> othersFiltered;
    if (q.isEmpty) {
      othersFiltered =
          _others.where((it) => !_pinnedIdSet.contains(it['id'])).toList();
    } else if (_indexReady) {
      othersFiltered = BookSearchIndex()
          .search(widget.libraryId, q, limit: 80)
          .map((h) => h.item)
          .where((it) => _isBook(it) && !_pinnedIdSet.contains(it['id']))
          .toList();
    } else if (_remoteHits != null) {
      othersFiltered = _remoteHits!
          .where((it) => !_pinnedIdSet.contains(it['id']))
          .toList();
    } else {
      othersFiltered = _others
          .where((it) => !_pinnedIdSet.contains(it['id']) && matches(it))
          .toList();
    }

    _PickerStatus? footer;
    if (q.isEmpty && !_indexReady) {
      if (_initialLoading) {
        footer = _PickerStatus.loading;
      } else if (_initialFailed && _others.isEmpty) {
        footer = _PickerStatus.failed;
      } else if (_hasMore) {
        footer = _loadingMore ? _PickerStatus.loading : _PickerStatus.loadMore;
      }
    } else if (q.isNotEmpty && !_indexReady) {
      if (_searching) {
        footer = _PickerStatus.loading;
      } else if (_searchFailed && _remoteHits == null) {
        footer = _PickerStatus.failed;
      }
    }

    final hasItems = pinnedFiltered.isNotEmpty || othersFiltered.isNotEmpty;
    final showCenterSpinner = !hasItems &&
        ((_initialLoading && q.isEmpty) ||
            (_searching && q.isNotEmpty && !_indexReady));
    final showCenterFailed = !hasItems &&
        ((_initialFailed && q.isEmpty && !_indexReady) ||
            (_searchFailed && q.isNotEmpty && !_indexReady));

    final rows = <Object>[];
    void addGroup(String header, List<Map<String, dynamic>> items) {
      if (items.isEmpty) return;
      rows.add(header);
      rows.addAll(items);
    }

    if (_pinned.isEmpty) {
      addGroup(l.repairPickAllSection, othersFiltered);
    } else {
      addGroup(l.repairPickAbsorbingSection, pinnedFiltered);
      if (othersFiltered.isNotEmpty || footer != null) {
        rows.add(l.repairPickOtherSection);
        rows.addAll(othersFiltered);
      }
    }
    if (footer != null && !showCenterSpinner && !showCenterFailed) {
      rows.add(footer);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.repairPickTitle,
                      style: tt.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: _onQueryChanged,
                decoration: InputDecoration(
                  prefixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : const Icon(Icons.search_rounded),
                  hintText: l.repairPickSearch,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            Expanded(
              child: showCenterSpinner
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          Text(l.repairPickLoading,
                              style: tt.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    )
                  : showCenterFailed
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l.repairPickLoadFailed,
                                  style: tt.bodyMedium),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => unawaited(_loadPage(reset: true)),
                                child: Text(l.retry),
                              ),
                            ],
                          ),
                        )
                      : !hasItems && !(_initialLoading && q.isEmpty)
                          ? Center(
                              child: Text(
                                l.repairPickEmpty,
                                style: tt.bodyMedium
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            )
                          : NotificationListener<ScrollNotification>(
                              onNotification: (n) {
                                if (!_indexReady &&
                                    q.isEmpty &&
                                    _hasMore &&
                                    !_loadingMore &&
                                    !_initialLoading &&
                                    n.metrics.pixels >=
                                        n.metrics.maxScrollExtent - 240) {
                                  unawaited(_loadPage());
                                }
                                return false;
                              },
                              child: ListView.builder(
                                controller: scrollController,
                                itemCount: rows.length,
                                itemBuilder: (_, i) {
                                  final row = rows[i];
                                  if (row is _PickerStatus) {
                                    return _statusTile(context, row);
                                  }
                                  if (row is String) {
                                    final isPinned =
                                        row == l.repairPickAbsorbingSection;
                                    return Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 14, 16, 6),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isPinned
                                                ? Icons
                                                    .play_circle_fill_rounded
                                                : Icons.library_books_outlined,
                                            size: 16,
                                            color: isPinned
                                                ? cs.primary
                                                : cs.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            row,
                                            style: tt.labelLarge?.copyWith(
                                              color: isPinned
                                                  ? cs.primary
                                                  : cs.onSurfaceVariant,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }
                                  final it = row as Map<String, dynamic>;
                                  final id = it['id'] as String? ?? '';
                                  final title = _title(it);
                                  final author = _author(it);
                                  final pinned = _pinnedIdSet.contains(id);
                                  return ListTile(
                                    leading: pinned
                                        ? Icon(
                                            Icons.play_circle_fill_rounded,
                                            color: cs.primary,
                                          )
                                        : null,
                                    title: Text(
                                      title.isEmpty
                                          ? l.repairUnknownBook
                                          : title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: author.isEmpty
                                        ? null
                                        : Text(
                                            author,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                    trailing: const Icon(
                                        Icons.chevron_right_rounded),
                                    onTap: () => Navigator.of(context).pop(it),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        );
      },
    );
  }
}

/// First rebuild confirmation. Opens immediately from the shelf summary while
/// the light item fetch (expanded=0) runs, then fills in the duplicate-track
/// summary and only enables "Continue" once the item data is available.
class _RebuildConfirmDialog extends StatelessWidget {
  const _RebuildConfirmDialog({
    required this.title,
    required this.itemId,
    required this.fallbackTracks,
    required this.fullFuture,
  });

  final String title;
  final String itemId;
  final int fallbackTracks;
  final Future<Map<String, dynamic>?> fullFuture;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return FutureBuilder<Map<String, dynamic>?>(
      future: fullFuture,
      builder: (dialogCtx, snap) {
        final full = snap.data;
        final loading = snap.connectionState != ConnectionState.done;
        final dups = full == null ? null : findDuplicateAudioTracks(full);
        final inPlace = full != null && repairInPlaceInos(full) != null;
        final ready = !loading && full != null;
        final tracks = full == null
            ? (fallbackTracks > 0 ? fallbackTracks : null)
            : repairAudioTracksOf(full).length;
        final dialogTitle = !ready
            ? l.repairRebuildConfirmTitle
            : inPlace
                ? l.repairRebuildConfirmTitleInPlace
                : l.repairRebuildUnavailableTitle;
        return AlertDialog(
          title: Text(dialogTitle),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  tracks == null
                      ? '${l.repairOldItemIdLabel}: $itemId'
                      : '${l.repairOldItemIdLabel}: $itemId · '
                          '${l.repairTrackCount(tracks)}',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                if (loading)
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l.repairRebuildLoadingItem,
                          style: tt.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  )
                else if (full == null)
                  Text(
                    l.repairRebuildFailed('404'),
                    style: tt.bodyMedium?.copyWith(
                      color: cs.error,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else ...[
                  Text(
                    dups!.hasDuplicates
                        ? l.repairRebuildDuplicateFound(
                            dups.extraTracks, dups.duplicateGroups)
                        : l.repairRebuildNoDuplicates,
                    style: tt.bodyMedium?.copyWith(
                      color: dups.hasDuplicates
                          ? cs.error
                          : cs.onSurfaceVariant,
                      fontWeight: dups.hasDuplicates
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    inPlace
                        ? l.repairRebuildConfirmBodyInPlace
                        : l.repairRebuildUnavailableBody,
                    style: tt.bodySmall?.copyWith(
                      color: inPlace ? null : cs.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(ready && !inPlace ? l.repairClose : l.cancel),
            ),
            if (!ready || inPlace)
              FilledButton(
                onPressed: ready ? () => Navigator.of(dialogCtx).pop(true) : null,
                child: Text(l.repairContinue),
              ),
          ],
        );
      },
    );
  }
}
