import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/absorbing_repair.dart';

/// Formats seconds as H:MM:SS (or MM:SS under an hour) for repair dialogs.
String formatRepairDuration(double seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

enum RepairMissingActionKind { migrate, removeOnly }

class RepairMissingAction {
  final RepairMissingActionKind kind;
  final RepairBookCandidate? candidate;

  const RepairMissingAction(this.kind, {this.candidate});
}

/// The dialog shown when a server-404 Absorbing entry has a valid same-book
/// replacement: offers "migrate old progress to the new item and remove the
/// old card", "remove old card only", or cancel.
Future<RepairMissingAction?> showMissingEntryRepairDialog(
  BuildContext context,
  MissingAbsorbingEntry entry,
) {
  return showDialog<RepairMissingAction>(
    context: context,
    builder: (ctx) => _MissingEntryRepairDialog(entry: entry),
  );
}

class _MissingEntryRepairDialog extends StatefulWidget {
  final MissingAbsorbingEntry entry;
  const _MissingEntryRepairDialog({required this.entry});

  @override
  State<_MissingEntryRepairDialog> createState() =>
      _MissingEntryRepairDialogState();
}

class _MissingEntryRepairDialogState
    extends State<_MissingEntryRepairDialog> {
  int _selected = -1;

  @override
  void initState() {
    super.initState();
    // One candidate can be used right away; several need a deliberate pick so
    // progress is never written to the wrong same-name item by default.
    _selected = widget.entry.candidates.length == 1 ? 0 : -1;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final entry = widget.entry;
    final cut = entry.candidates;

    Widget titleBlock({
      required String title,
      String? subtitle,
      String? author,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.trim().isEmpty ? l.repairUnknownBook : title.trim(),
            style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null && subtitle.trim().isNotEmpty)
            Text(
              subtitle.trim(),
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (author != null && author.trim().isNotEmpty)
            Text(
              author.trim(),
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      );
    }

    Widget candidateTile(int i) {
      final c = cut[i];
      final selected = i == _selected;
      final dups = c.duplicates;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selected = i),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? cs.primary : cs.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
              color: selected
                  ? cs.primaryContainer.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleBlock(
                        title: c.title,
                        subtitle: c.subtitle,
                        author: c.author,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${c.matchKind == BookMatchKind.path ? l.repairMatchByPath : l.repairMatchByTitleAuthor}'
                        ' · ${l.repairTrackCount(c.trackCount)}'
                        '${dups.hasDuplicates ? ' · ${l.repairDuplicateCount(dups.duplicateGroups)}' : ''}',
                        style: tt.bodySmall?.copyWith(
                          color: dups.hasDuplicates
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
        ),
      );
    }

    return AlertDialog(
      title: Text(l.repairAbsorbingSection),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 18, color: cs.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l.repairMissingBadge,
                      style: tt.labelMedium?.copyWith(color: cs.error),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              titleBlock(
                title: entry.title,
                subtitle: entry.subtitle,
                author: entry.author,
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
                ].join(' · '),
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (cut.isEmpty)
                Text(
                  l.repairNoCandidateHint,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                )
              else ...[
                Text(
                  l.repairNewCandidate,
                  style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (cut.length > 1) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.repairMultiCandidateHint(cut.length),
                    style: tt.bodySmall?.copyWith(color: cs.primary),
                  ),
                ],
                const SizedBox(height: 8),
                for (var i = 0; i < cut.length; i++) candidateTile(i),
                const SizedBox(height: 4),
                Text(
                  l.repairMigrationNote,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            const RepairMissingAction(RepairMissingActionKind.removeOnly),
          ),
          style: TextButton.styleFrom(foregroundColor: cs.error),
          child: Text(l.repairRemoveCardOnly),
        ),
        FilledButton(
          onPressed: cut.isEmpty || _selected < 0
              ? null
              : () => Navigator.of(context).pop(
                    RepairMissingAction(
                      RepairMissingActionKind.migrate,
                      candidate: cut[_selected],
                    ),
                  ),
          child: Text(l.repairMigrateButton),
        ),
      ],
    );
  }
}

/// Second confirmation after a migration candidate was picked (or found by a
/// rebuild scan). Always shown, even for a single candidate, so a same-name
/// book from another folder/author can never receive progress by default.
Future<bool> confirmRepairCandidateMigration(
  BuildContext context, {
  required MissingAbsorbingEntry entry,
  required RepairBookCandidate candidate,
}) async {
  final l = AppLocalizations.of(context)!;
  final cs = Theme.of(context).colorScheme;
  final tt = Theme.of(context).textTheme;
  final title =
      candidate.title.trim().isEmpty ? l.repairUnknownBook : candidate.title.trim();
  final dups = candidate.duplicates;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.repairCandidateConfirmTitle(title)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.repairCandidateConfirmHint, style: tt.bodyMedium),
              const SizedBox(height: 10),
              Text('${l.repairOldItemIdLabel}: ${entry.oldId}',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              Text('${l.repairNewItemIdLabel}: ${candidate.id}',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 8),
              Text(
                title,
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (candidate.subtitle.trim().isNotEmpty)
                Text(
                  candidate.subtitle.trim(),
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              if (candidate.author.trim().isNotEmpty)
                Text(
                  candidate.author.trim(),
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              const SizedBox(height: 4),
              Text(
                [
                  candidate.matchKind == BookMatchKind.path
                      ? l.repairMatchByPath
                      : l.repairMatchByTitleAuthor,
                  l.repairTrackCount(candidate.trackCount),
                  if (dups.hasDuplicates)
                    l.repairDuplicateCount(dups.duplicateGroups),
                ].join(' · '),
                style: tt.bodySmall?.copyWith(
                  color: dups.hasDuplicates ? cs.error : cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l.repairMigrationNote,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l.repairCandidateConfirmButton),
        ),
      ],
    ),
  );
  return ok == true;
}
