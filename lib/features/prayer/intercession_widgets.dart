import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/api/api_client.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_repository.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../seed/seed_models.dart' show formatAmount;
import '../common/sheets.dart';
import 'prayer_widgets.dart';

/// Heures « 05:00, 12:00 et 21:00 ».
String joinTimes(AppLocalizations l10n, List<String> times) {
  if (times.isEmpty) return '';
  if (times.length == 1) return times.first;
  return '${times.sublist(0, times.length - 1).join(', ')} ${l10n.interAnd} ${times.last}';
}

/// Créneaux lisibles : « Chaque jour pendant 7 jours à 05:00 et 21:00 » ou « Une fois, à 20:00 ».
String scheduleText(AppLocalizations l10n, CommitMode mode, int days, List<String> times) {
  final t = joinTimes(l10n, times);
  return mode == CommitMode.daily ? l10n.interScheduleDaily(days, t) : l10n.interScheduleOnce(t);
}

bool _tzReady = false;

/// Le fuseau de l'intercesseur diffère-t-il de celui de l'appareil ? (faux si inconnu)
bool timezoneDiffers(String zone) {
  if (zone.isEmpty) return false;
  try {
    if (!_tzReady) {
      tzdata.initializeTimeZones();
      _tzReady = true;
    }
    final now = DateTime.now();
    return tz.getLocation(zone).timeZone(now.millisecondsSinceEpoch).offset != now.timeZoneOffset;
  } catch (_) {
    return false;
  }
}

/// « aujourd'hui à 21:00 », « demain à 06:00 » ou « le 3 janv. à 21:00 » (heure locale de l'appareil).
String nextPrayerWhen(BuildContext context, DateTime at, {DateTime? now}) {
  final l10n = context.l10n;
  final n = now ?? DateTime.now();
  final local = at.toLocal();
  final time = DateFormat.Hm(context.intlLocale).format(local);
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(n.year, n.month, n.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return l10n.interWhenToday(time);
  if (diff == 1) return l10n.interWhenTomorrow(time);
  return l10n.interWhenDate(DateFormat.MMMd(context.intlLocale).format(local), time);
}

/// Message d'erreur lisible pour les actions des intercesseurs (conflits expliqués).
String intercessionError(BuildContext context, Object e) {
  if (e is ApiException && e.status == 409 && looksTechnical(e.message)) return context.l10n.interErrConflict;
  return friendlyMessage(e);
}

String commitStatusLabel(AppLocalizations l10n, CommitStatus s) => switch (s) {
      CommitStatus.active => l10n.interStatusActive,
      CommitStatus.completed => l10n.interStatusCompleted,
      CommitStatus.withdrawn => l10n.interStatusWithdrawn,
    };

/// Petite pastille de statut d'un engagement.
class CommitStatusPill extends StatelessWidget {
  const CommitStatusPill(this.status, {super.key});
  final CommitStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: status == CommitStatus.active ? c.accentSoft : c.background,
        shape: StadiumBorder(side: BorderSide(color: status == CommitStatus.active ? c.accentSoft : c.separator)),
      ),
      child: Text(commitStatusLabel(context.l10n, status),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1Emphasized.tint(status == CommitStatus.active ? c.accentText : c.secondaryLabel)),
    );
  }
}

/// « 9 prières sur 12 prévues (75 %) · 3 manquées ».
String attendanceSummary(AppLocalizations l10n, Attendance a) {
  final main = a.rate == null ? l10n.interAttendance(a.prayed, a.planned) : l10n.interAttendanceRate(a.prayed, a.planned, a.rate!);
  return a.missed > 0 ? '$main · ${l10n.interAttendanceMissed(a.missed)}' : main;
}

String? endReasonLabel(AppLocalizations l10n, String? reason) => switch (reason) {
      'ANSWERED' => l10n.interEndAnswered,
      'CLOSED' => l10n.interEndClosed,
      'REQUEST_DELETED' => l10n.interEndDeleted,
      'EXPIRED' => l10n.interEndExpired,
      'WITHDRAWN' => l10n.interEndWithdrawn,
      'SUSPENDED' => l10n.interEndSuspended,
      _ => null,
    };

String slotStateLabel(AppLocalizations l10n, SlotState s) => switch (s) {
      SlotState.prayed => l10n.interSlotPrayed,
      SlotState.missed => l10n.interSlotMissed,
      SlotState.upcoming => l10n.interSlotUpcoming,
    };

IconData slotStateIcon(SlotState s) => switch (s) {
      SlotState.prayed => CupertinoIcons.checkmark_circle_fill,
      SlotState.missed => CupertinoIcons.xmark_circle,
      SlotState.upcoming => CupertinoIcons.clock,
    };

/// Un intercesseur qui prie pour la demande du fidèle : avatar, nom, église, créneaux, mot,
/// assiduité (détail jour par jour dépliable), statut. « Signaler » ouvre une feuille avec la raison.
/// Inactif ou suspendu : grisé.
class PrayerIntercessorCard extends ConsumerStatefulWidget {
  const PrayerIntercessorCard({super.key, required this.intercessor, this.requestId});
  final PrayerIntercessor intercessor;

  /// Ma demande (pour « Faire une offrande »).
  final String? requestId;

  @override
  ConsumerState<PrayerIntercessorCard> createState() => _PrayerIntercessorCardState();
}

class _PrayerIntercessorCardState extends ConsumerState<PrayerIntercessorCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final i = widget.intercessor;
    final att = i.attendance;
    final ended = i.status != CommitStatus.active || i.inactive;
    final endText = ended ? endReasonLabel(l10n, i.endReason) : null;
    final grey = i.inactive || i.endReason == 'SUSPENDED';
    final card = Container(
      key: ValueKey('intercessor-${i.id}'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(seed: i.id, name: i.displayName, imageUrl: i.photoUrl, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                key: ValueKey('intercessor-open-${i.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => context.push('/intercessors/${i.id}'),
                child: Text(i.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(c.accentText)),
              ),
              if ((i.churchName ?? '').isNotEmpty)
                Text(i.churchName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
          const SizedBox(width: 8),
          Flexible(child: CommitStatusPill(i.inactive && i.status == CommitStatus.active ? CommitStatus.completed : i.status)),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(CupertinoIcons.clock, size: 14, color: c.secondaryLabel),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [scheduleText(l10n, i.mode, i.days, i.times), if (timezoneDiffers(i.timezone)) l10n.interTimezoneNote(i.timezone)].join(' · '),
              key: const ValueKey('intercessor-schedule'),
              style: AppText.footnote.tint(c.label).copyWith(height: 1.35),
            ),
          ),
        ]),
        if (i.nextSlotAt != null && !ended) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Text(l10n.interNextPrayer(nextPrayerWhen(context, i.nextSlotAt!)), key: ValueKey('next-prayer-${i.id}'), style: AppText.footnoteEmphasized.tint(c.accentText)),
          ),
        ],
        if (endText != null) ...[
          const SizedBox(height: 4),
          Text(endText, key: ValueKey('end-reason-${i.id}'), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
        ],
        if ((i.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('« ${i.note} »', style: AppText.subheadline.tint(c.label).copyWith(height: 1.4, fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(CupertinoIcons.hand_raised_fill, size: 14, color: c.accentText)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(att != null && !att.isEmpty ? attendanceSummary(l10n, att) : l10n.interCheckInsCount(i.checkIns),
                key: ValueKey('attendance-${i.id}'), style: AppText.footnoteEmphasized.tint(c.accentText).copyWith(height: 1.35)),
          ),
          CupertinoButton(
            key: ValueKey('report-${i.id}'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 36),
            onPressed: () => showReportSheet(context, id: i.id, name: i.displayName),
            child: Text(l10n.interReport, style: AppText.footnote.tint(c.secondaryLabel)),
          ),
        ]),
        if (i.offeredTotal > 0) ...[
          const SizedBox(height: 4),
          Text(l10n.offerAlreadyGiven(formatAmount(i.offeredTotal)), key: ValueKey('offered-${i.id}'), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
        ],
        if (i.canOffer && widget.requestId != null) ...[
          const SizedBox(height: 8),
          SecondaryButton(
            key: ValueKey('offer-${i.id}'),
            label: l10n.interOfferAction,
            icon: CupertinoIcons.gift,
            height: 44,
            onPressed: () => context.push('/prayers/${widget.requestId}/offer/${i.id}'),
          ),
        ],
        if (att != null && att.days.isNotEmpty) ...[
          CupertinoButton(
            key: ValueKey('attendance-toggle-${i.id}'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 36),
            onPressed: () => setState(() => _open = !_open),
            child: Text(_open ? l10n.interAttendanceHide : l10n.interAttendanceShow, style: AppText.footnote.tint(c.accentText)),
          ),
          if (_open) AttendanceDays(key: ValueKey('attendance-days-${i.id}'), days: att.days),
        ],
      ]),
    );
    return grey ? Opacity(opacity: 0.55, child: card) : card;
  }
}

/// Jour par jour : créneaux priés, manqués, à venir.
class AttendanceDays extends StatelessWidget {
  const AttendanceDays({super.key, required this.days});
  final List<AttendanceDay> days;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final d in days)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 92,
              child: Text(_dayLabel(context, d.date), style: AppText.footnote.tint(c.secondaryLabel)),
            ),
            Expanded(
              child: Wrap(spacing: 10, runSpacing: 4, children: [
                for (final s in d.slots)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(slotStateIcon(s.state), size: 14, color: s.state == SlotState.prayed ? c.accentText : c.secondaryLabel),
                    const SizedBox(width: 4),
                    Semantics(
                      label: '${s.time} ${slotStateLabel(l10n, s.state)}',
                      excludeSemantics: true,
                      child: Text(s.time, style: AppText.footnote.tint(s.state == SlotState.missed ? c.secondaryLabel : c.label).tabular),
                    ),
                  ]),
              ]),
            ),
          ]),
        ),
    ]);
  }

  static String _dayLabel(BuildContext context, String date) {
    final d = DateTime.tryParse(date);
    return d == null ? date : DateFormat.MMMEd(context.intlLocale).format(d);
  }
}

/// Feuille « Signaler » : la raison (3 à 500 caractères), puis envoi.
///
/// Par défaut, le signalement d'un intercesseur ; [send] et [alreadyText] servent aux autres profils
/// (serviteurs de Dieu).
Future<void> showReportSheet(BuildContext context,
    {required String id, required String name, Future<void> Function(WidgetRef ref, String id, String reason)? send, String? alreadyText}) async {
  final sent = await showAppSheet<bool>(context, _ReportSheet(id: id, name: name, send: send, alreadyText: alreadyText));
  if (sent == true && context.mounted) showBanner(context, context.l10n.interReported, kind: BannerKind.success);
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.id, required this.name, this.send, this.alreadyText});
  final String id;
  final String name;
  final Future<void> Function(WidgetRef ref, String id, String reason)? send;
  final String? alreadyText;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _reason = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final text = _reason.text.trim();
    if (text.length < reportReasonMin) {
      setState(() => _error = l10n.interErrReason);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final custom = widget.send;
      if (custom != null) {
        await custom(ref, widget.id, text);
      } else {
        await ref.read(intercessionRepositoryProvider).report(widget.id, text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is ApiException && e.status == 409 ? (widget.alreadyText ?? l10n.interReportedAlready) : friendlyMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.interReportTitle(widget.name), style: AppText.title2),
          const SizedBox(height: 8),
          Text(l10n.interReportBody, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
          const SizedBox(height: 14),
          PrayerTextField(key: const ValueKey('report-reason'), controller: _reason, placeholder: l10n.interReportHint, maxLength: reportReasonMax, minLines: 3),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, key: const ValueKey('report-error'), style: AppText.footnote.tint(c.label)),
            ),
          PrimaryButton(key: const ValueKey('report-send'), label: l10n.interReportSend, loading: _sending, onPressed: _send),
        ]),
      ),
    );
  }
}

/// Lien discret vers l'espace intercesseur (écrans de prière).
class IntercessorSpaceLink extends StatelessWidget {
  const IntercessorSpaceLink({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CupertinoButton(
        key: const ValueKey('intercessor-space-link'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => context.push('/intercession'),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.hand_raised_fill, size: 16, color: c.accentText),
          const SizedBox(width: 6),
          Flexible(child: Text(context.l10n.interSpaceLink, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(c.accentText))),
          Icon(CupertinoIcons.chevron_forward, size: 14, color: c.accentText),
        ]),
      ),
    );
  }
}

/// Lien vers l'annuaire public des intercesseurs.
class IntercessorDirectoryLink extends StatelessWidget {
  const IntercessorDirectoryLink({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CupertinoButton(
        key: const ValueKey('intercessor-directory-link'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 36),
        onPressed: () => context.push('/intercessors'),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.person_2, size: 16, color: c.accentText),
          const SizedBox(width: 6),
          Flexible(child: Text(context.l10n.interDiscover, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(c.accentText))),
          Icon(CupertinoIcons.chevron_forward, size: 14, color: c.accentText),
        ]),
      ),
    );
  }
}
