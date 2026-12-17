import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/player_settings.dart';
import '../services/serial_tracking_service.dart';

/// State banner across the bottom of cover art: a finished check + "Finished"
/// (green, or "Skimmed" in amber for a BookOrbit book marked skimmed) and a
/// downloaded arrow + "Downloaded" (white), stacked, over a strong
/// dark scrim so they stay legible on any artwork. Place across the bottom of a
/// cover Stack:
///   Positioned(left: 0, right: 0, bottom: 0, child: CoverStateBadges(...))
class CoverStateBadges extends StatelessWidget {
  final bool isDownloaded;
  final bool isFinished;
  final bool isSkimmed;
  final double iconSize;
  final int savedChapters;
  final int totalChapters;

  /// Shows just the icons (no text labels), for covers too small to fit the
  /// full banner like the search result tiles.
  final bool iconOnly;

  /// Rounds the banner's bottom corners to match covers that aren't clipped by
  /// a parent ClipRRect (e.g. some cards).
  final BorderRadius? borderRadius;

  const CoverStateBadges({
    super.key,
    required this.isDownloaded,
    this.isFinished = false,
    this.isSkimmed = false,
    this.iconSize = 13,
    this.savedChapters = 0,
    this.totalChapters = 0,
    this.iconOnly = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDownloaded && !isFinished) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final green = Colors.greenAccent.shade400;
    final skimmed = isFinished && isSkimmed;
    final doneIcon = skimmed ? Icons.fast_forward_rounded : Icons.check_circle_rounded;
    final doneColor = skimmed ? Colors.amberAccent.shade200 : green;
    if (iconOnly) return _iconOnly(doneIcon, doneColor);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.92),
            Colors.black.withValues(alpha: 0.55),
            Colors.black.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.6, 1.0],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isFinished)
            _row(doneIcon, skimmed ? l.readStatusSkimmed : l.finished, doneColor),
          if (isFinished && isDownloaded) const SizedBox(height: 2),
          if (isDownloaded)
            Builder(builder: (context) {
              final partial = totalChapters > 0 && savedChapters < totalChapters;
              final savedLabel = partial
                  ? AppLocalizations.of(context)!.coverSavedCount(savedChapters, totalChapters)
                  : AppLocalizations.of(context)!.saved;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_rounded, size: 11, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(savedLabel, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _iconOnly(IconData doneIcon, Color doneColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.9),
            Colors.black.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isFinished) Icon(doneIcon, size: iconSize, color: doneColor),
          if (isFinished && isDownloaded) const SizedBox(width: 3),
          if (isDownloaded) Icon(Icons.download_rounded, size: iconSize, color: Colors.white),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: color),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color)),
      ],
    );
  }
}

/// Teal "连载中" badge shown on a followed book's cover. It mirrors
/// [CoverFinishedBadge]'s text pill format, padding, radius and typography so
/// the two corner badges line up in the library. Listens to
/// [SerialTrackingService] itself so every cover updates the moment follow is
/// toggled without rebuilding the whole grid.
class CoverFollowingBadge extends StatelessWidget {
  final String itemId;
  final double fontSize;
  /// Background alpha; the Absorbing card passes a lower value so the badge
  /// sits a little lighter over its cover while library covers stay solid.
  final double backgroundOpacity;
  /// Use a blurred translucent fill over large cover art (the Absorbing card).
  /// Kept opt-in: a BackdropFilter per small grid tile is too expensive.
  final bool frosted;

  const CoverFollowingBadge({
    super.key,
    required this.itemId,
    this.fontSize = 9,
    this.backgroundOpacity = 0.92,
    this.frosted = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SerialTrackingService.instance,
      builder: (context, _) {
        if (itemId.length > 36 ||
            !SerialTrackingService.instance.isFollowed(itemId)) {
          return const SizedBox.shrink();
        }
        final l = AppLocalizations.of(context)!;
        final iconSize = fontSize <= 9 ? 11.0 : fontSize + 2;
        final content = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_active_rounded,
                size: iconSize, color: Colors.white),
            const SizedBox(width: 3),
            Text(
              l.serialBadgeFollowing,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );
        if (!frosted) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF2E7F8F).withValues(alpha: backgroundOpacity),
              borderRadius: BorderRadius.circular(9),
            ),
            child: content,
          );
        }
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2E7F8F)
                      .withValues(alpha: backgroundOpacity),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Compact download-status chip for covers. When [surfaceTone] is true
/// (default false), the chip uses theme surface colors instead of the
/// dark/white overlay palette, so it can sit *outside* the cover artwork (e.g.
/// centered below a grid cover).
///
/// The "finished" check is no longer part of this chip — it lives in the
/// top-right corner via [CoverFinishedBadge].

/// Green "Finished" badge for the top-right corner of a cover. The display
/// style is controlled by the global `finishedBadgeMode` setting: with the
/// "Finished" label (default), icon-only, or hidden entirely. Rebuilds when
/// the setting changes.
class CoverFinishedBadge extends StatelessWidget {
  /// A BookOrbit book marked "skimmed" shows an amber fast-forward badge
  /// instead of the green "Finished" badge.
  final bool isSkimmed;

  const CoverFinishedBadge({super.key, this.isSkimmed = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PlayerSettings.settingsChanged,
      builder: (context, _) {
        final l = AppLocalizations.of(context)!;
        final background = (isSkimmed
                ? Colors.amber.shade700
                : Colors.green.shade700)
            .withValues(alpha: 0.92);
        final icon = isSkimmed
            ? Icons.fast_forward_rounded
            : Icons.check_circle_rounded;
        final mode = PlayerSettings.finishedBadgeMode;
        if (mode == 'off') return const SizedBox.shrink();
        if (mode == 'icon') {
          return Container(
            padding: const EdgeInsets.all(3),
            decoration:
                BoxDecoration(color: background, shape: BoxShape.circle),
            child: Icon(icon, size: 12, color: Colors.white),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 11, color: Colors.white),
              const SizedBox(width: 3),
              Text(
                isSkimmed ? l.readStatusSkimmed : l.finished,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Small book icon for a cover corner, on books that come with an ebook,
/// with headphones beside it when the ebook reads itself aloud:
///   Positioned(top: 4, left: 4, child: EbookCoverBadge())
class EbookCoverBadge extends StatelessWidget {
  final bool readAlong;
  const EbookCoverBadge({super.key, this.readAlong = false});

  @override
  Widget build(BuildContext context) {
    if (readAlong) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.menu_book_rounded, size: 11, color: Colors.white),
          SizedBox(width: 2),
          Icon(Icons.headphones_rounded, size: 11, color: Colors.white),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.menu_book_rounded, size: 11, color: Colors.white),
    );
  }
}
