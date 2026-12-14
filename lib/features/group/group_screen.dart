import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../shared/providers/player_providers.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/maybe_colors.dart';
import '../../shared/widgets/maybe_widgets.dart';
import 'group_controller.dart';
import 'models/group_models.dart';

/// Group Speaker: start or join a session, then see the room.
class GroupScreen extends ConsumerWidget {
  /// Code from an invite link; the join form is pre-filled with it.
  final String? initialCode;
  const GroupScreen({super.key, this.initialCode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) {
      // Browsers cannot hold audio this precisely in the background.
      return Scaffold(
        backgroundColor: MaybeColors.ink,
        appBar: AppBar(backgroundColor: MaybeColors.ink),
        body: const Center(
          child: EmptyState(
            icon: Icons.speaker_group_outlined,
            title: 'Group speaker is in the app',
            message:
                'Open May~be on Android or iOS to start or join a session.',
          ),
        ),
      );
    }
    final state = ref.watch(groupControllerProvider);
    return Scaffold(
      backgroundColor: MaybeColors.ink,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: state.inSession || state.phase == GroupPhase.connecting
              ? (state.session == null
                  ? const _Connecting(key: ValueKey('connecting'))
                  : const _SessionView(key: ValueKey('session')))
              : _StartJoinView(
                  key: const ValueKey('start'), initialCode: initialCode),
        ),
      ),
    );
  }
}

class _Connecting extends StatelessWidget {
  const _Connecting({super.key});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 16),
          Text('Joining the room…',
              style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

// =============================================================================
// Start or join

class _StartJoinView extends ConsumerStatefulWidget {
  final String? initialCode;
  const _StartJoinView({super.key, this.initialCode});

  @override
  ConsumerState<_StartJoinView> createState() => _StartJoinViewState();
}

class _StartJoinViewState extends ConsumerState<_StartJoinView> {
  late final TextEditingController _name =
      TextEditingController(text: 'My phone');
  late final TextEditingController _code =
      TextEditingController(text: widget.initialCode ?? '');

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _displayName =>
      _name.text.trim().isEmpty ? 'Phone' : _name.text.trim();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(groupControllerProvider);
    final controller = ref.read(groupControllerProvider.notifier);
    final accent = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    final invited = widget.initialCode != null;

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/'),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ],
        ),
        const ScreenHeader(
            eyebrow: 'Group speaker', title: 'Many phones,\none speaker'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Text(
            'Forgot the Bluetooth speaker? Everyone opens May~be, joins with a code, '
            'and every phone plays the same song at the same moment. Make one phone the left '
            'side and another the right for real stereo.',
            style: text.bodyLarge
                ?.copyWith(color: MaybeColors.paperDim, height: 1.45),
          ),
        ),
        _SpeakerIllustration(accent: accent),
        const SizedBox(height: 24),
        _Section(
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            maxLength: 40,
            decoration: const InputDecoration(
                labelText: 'Your phone\'s name', counterText: ''),
          ),
        ),
        const SizedBox(height: 16),
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: _Banner(
                icon: Icons.error_outline_rounded,
                text: state.error!,
                color: MaybeColors.error),
          ),
        if (!invited) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
              onPressed: state.phase == GroupPhase.connecting
                  ? null
                  : () => controller.startSession(name: _displayName),
              icon: const Icon(Icons.speaker_group_rounded),
              label: const Text('Start a session'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('OR JOIN ONE', style: MaybeText.eyebrow),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
        ],
        _Section(
          child: TextField(
            controller: _code,
            autofocus: invited,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(
                fontFamily: MaybeFonts.mono, fontSize: 22, letterSpacing: 6),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
              LengthLimitingTextInputFormatter(groupCodeLength),
              _UpperCaseFormatter(),
            ],
            decoration: const InputDecoration(
                labelText: 'Session code', hintText: 'K7M2PQ'),
            onSubmitted: (_) => _join(),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: (invited ? FilledButton.icon : OutlinedButton.icon)(
            style: ButtonStyle(
                minimumSize:
                    WidgetStateProperty.all(const Size.fromHeight(52))),
            onPressed: state.phase == GroupPhase.connecting ? null : _join,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Join'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          child: Text(
            'Works with songs May~be streams as a direct file. Spotify, Apple Music and '
            'YouTube Music keep their audio locked, so those songs cannot play in sync.',
            style: MaybeText.meta.copyWith(height: 1.5),
          ),
        ),
      ],
    );
  }

  void _join() {
    ref
        .read(groupControllerProvider.notifier)
        .joinSession(codeOrLink: _code.text, name: _displayName);
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
          TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

/// Three phones, the outer two tinted as left and right.
class _SpeakerIllustration extends StatelessWidget {
  final Color accent;
  const _SpeakerIllustration({required this.accent});

  @override
  Widget build(BuildContext context) {
    Widget phone(String label, double tilt, double opacity) => Transform.rotate(
          angle: tilt,
          child: Container(
            width: 64,
            height: 112,
            decoration: BoxDecoration(
              color: MaybeColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: opacity)),
              boxShadow: [
                BoxShadow(
                    color: accent.withValues(alpha: opacity * 0.25),
                    blurRadius: 24)
              ],
            ),
            child: Center(
              child: Text(label,
                  style: MaybeText.eyebrow
                      .copyWith(color: accent.withValues(alpha: opacity))),
            ),
          ),
        );
    return SizedBox(
      height: 140,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          phone('L', -0.12, 0.9),
          const SizedBox(width: 18),
          phone('~', 0, 0.5),
          const SizedBox(width: 18),
          phone('R', 0.12, 0.9),
        ],
      ),
    );
  }
}

// =============================================================================
// In a session

class _SessionView extends ConsumerWidget {
  const _SessionView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupControllerProvider);
    final session = state.session!;
    final controller = ref.read(groupControllerProvider.notifier);
    final connected = session.members.where((m) => m.connected).length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/'),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _confirmLeave(context, controller, state.isHost),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Leave'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        ScreenHeader(
          eyebrow: 'Group speaker · ${_spaced(session.code)}',
          title: connected == 1
              ? 'Just you, so far'
              : '$connected phones, one sound',
        ),
        if (state.phase == GroupPhase.reconnecting)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: _Banner(
              icon: Icons.wifi_off_rounded,
              text: 'Reconnecting… the music keeps playing on this phone.',
              color: MaybeColors.ember,
            ),
          ),
        if (state.loadError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: _Banner(
                icon: Icons.error_outline_rounded,
                text: state.loadError!,
                color: MaybeColors.error),
          ),
        const SizedBox(height: 8),
        const _NowPlayingCard(),
        const SizedBox(height: 20),
        const _InviteCard(),
        const SizedBox(height: 28),
        SectionHeader(
          'Speakers',
          actionLabel: state.isHost && session.members.length > 1
              ? 'Auto arrange'
              : null,
          onAction: controller.autoArrange,
        ),
        for (final m in session.members) _MemberTile(member: m),
        if (state.isHost) const _ZonesRow(),
        const SizedBox(height: 28),
        const _MySyncCard(),
        const SizedBox(height: 28),
        _QueueSection(session: session, isHost: state.isHost),
      ],
    );
  }

  Future<void> _confirmLeave(
      BuildContext context, GroupController controller, bool isHost) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave the session?'),
        content: Text(isHost
            ? 'Another phone becomes the host and the music carries on there.'
            : 'This phone stops playing. You can join again with the code.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Leave')),
        ],
      ),
    );
    if (ok == true) await controller.leave();
  }
}

String _spaced(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

String _fmt(int ms) {
  final s = (ms / 1000).floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _NowPlayingCard extends ConsumerStatefulWidget {
  const _NowPlayingCard();
  @override
  ConsumerState<_NowPlayingCard> createState() => _NowPlayingCardState();
}

class _NowPlayingCardState extends ConsumerState<_NowPlayingCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(groupControllerProvider);
    final controller = ref.read(groupControllerProvider.notifier);
    final session = state.session!;
    final track = session.currentTrack;
    final p = session.playback;
    final accent = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    final pos = controller.currentPositionMs() ?? 0;
    final dur = track?.durationMs ?? 0;

    return _Section(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: MaybeColors.surface,
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accent.withValues(alpha: 0.16), MaybeColors.surface],
          ),
        ),
        child: track == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nothing queued', style: text.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    state.isHost
                        ? 'Start a song in May~be, then tap "Play my queue here" below.'
                        : 'Waiting for the host to pick a song.',
                    style: text.bodyMedium?.copyWith(color: MaybeColors.muted),
                  ),
                  if (state.isHost) ...[
                    const SizedBox(height: 14),
                    _UseMyQueueButton(),
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CoverArt(
                          url: track.artUrl,
                          seed: track.id,
                          size: 72,
                          radius: 12),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.status == GroupPlaybackStatus.preparing
                                  ? 'GETTING EVERY PHONE READY'
                                  : p.playing
                                      ? 'PLAYING ON ALL PHONES'
                                      : 'PAUSED',
                              style: MaybeText.eyebrow
                                  .copyWith(color: accent, fontSize: 10),
                            ),
                            const SizedBox(height: 4),
                            Text(track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontFamily: MaybeFonts.serif,
                                    fontSize: 24,
                                    color: MaybeColors.paper)),
                            Text(track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium
                                    ?.copyWith(color: MaybeColors.paperDim)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (state.isHost)
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(trackHeight: 3),
                      child: Slider(
                        value: dur == 0 ? 0 : (pos / dur).clamp(0.0, 1.0),
                        onChangeEnd: (v) => controller.seek((v * dur).round()),
                        onChanged: (_) {},
                      ),
                    )
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: dur == 0 ? 0 : (pos / dur).clamp(0.0, 1.0),
                        minHeight: 3,
                        backgroundColor: MaybeColors.hairline,
                      ),
                    ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Row(
                      children: [
                        Text(_fmt(pos), style: MaybeText.meta),
                        const Spacer(),
                        Text(_fmt(dur), style: MaybeText.meta),
                      ],
                    ),
                  ),
                  if (state.isHost)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Previous',
                          onPressed: controller.previous,
                          icon:
                              const Icon(Icons.skip_previous_rounded, size: 32),
                        ),
                        const SizedBox(width: 12),
                        IconButton.filled(
                          tooltip: p.playing
                              ? 'Pause everyone'
                              : 'Play on every phone',
                          onPressed:
                              p.playing ? controller.pause : controller.play,
                          style: IconButton.styleFrom(
                              fixedSize: const Size(64, 64)),
                          icon: Icon(
                              p.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 34),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          tooltip: 'Next',
                          onPressed: controller.next,
                          icon: const Icon(Icons.skip_next_rounded, size: 32),
                        ),
                      ],
                    )
                  else
                    Center(
                      child: Text('The host controls playback',
                          style: MaybeText.meta),
                    ),
                ],
              ),
      ),
    );
  }
}

class _UseMyQueueButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.queue_music_rounded),
      label: const Text('Play my queue here'),
      onPressed: () {
        final queue = ref.read(queueProvider).valueOrNull ?? const [];
        final index = ref.read(queueIndexProvider).valueOrNull ?? 0;
        final messenger = ScaffoldMessenger.of(context);
        if (queue.isEmpty) {
          messenger.showSnackBar(const SnackBar(
              content: Text('Your queue is empty. Start a song first.')));
          return;
        }
        final skipped = ref
            .read(groupControllerProvider.notifier)
            .setQueue(queue, startIndex: index < 0 ? 0 : index);
        if (skipped == queue.length) {
          messenger.showSnackBar(const SnackBar(
            content: Text(
                'None of these songs can play in sync. Spotify, Apple Music and YouTube Music lock their audio.'),
          ));
        } else if (skipped > 0) {
          messenger.showSnackBar(SnackBar(
              content: Text(
                  'Skipped $skipped song${skipped == 1 ? '' : 's'} that cannot play in sync.')));
        }
      },
    );
  }
}

class _InviteCard extends ConsumerWidget {
  const _InviteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupControllerProvider);
    final code = state.session!.code;
    final link = state.joinUrl ?? 'https://maybe.app/g/$code';
    final text = Theme.of(context).textTheme;

    return _Section(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: MaybeColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MaybeColors.hairline),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: MaybeColors.paper,
                  borderRadius: BorderRadius.circular(12)),
              child: QrImageView(
                data: link,
                size: 112,
                padding: EdgeInsets.zero,
                eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square, color: MaybeColors.ink),
                dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: MaybeColors.ink),
                semanticsLabel: 'QR code to join session $code',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('INVITE', style: MaybeText.eyebrow),
                  const SizedBox(height: 6),
                  SelectableText(
                    _spaced(code),
                    style: const TextStyle(
                        fontFamily: MaybeFonts.mono,
                        fontSize: 26,
                        letterSpacing: 4,
                        color: MaybeColors.paper),
                  ),
                  const SizedBox(height: 4),
                  Text('Scan, or type the code in May~be.',
                      style:
                          text.bodySmall?.copyWith(color: MaybeColors.muted)),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: link));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Invite link copied')));
                      }
                    },
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('Copy link'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _roleColor(SpeakerRole role, Color accent) {
  switch (role) {
    case SpeakerRole.left:
      return const Color(0xFF7CC4B0);
    case SpeakerRole.right:
      return const Color(0xFFB79CFF);
    case SpeakerRole.bass:
      return const Color(0xFFFF7A6B);
    case SpeakerRole.muted:
      return MaybeColors.faint;
    case SpeakerRole.stereo:
    case SpeakerRole.center:
      return accent;
  }
}

String _roleGlyph(SpeakerRole role) => switch (role) {
      SpeakerRole.stereo => 'LR',
      SpeakerRole.left => 'L',
      SpeakerRole.right => 'R',
      SpeakerRole.center => 'C',
      SpeakerRole.bass => 'B',
      SpeakerRole.muted => '–',
    };

Color _syncColor(SyncQuality q) => switch (q) {
      SyncQuality.tight => const Color(0xFF7CC4B0),
      SyncQuality.ok => MaybeColors.ember,
      SyncQuality.drifting => MaybeColors.error,
      SyncQuality.unknown => MaybeColors.faint,
    };

class _MemberTile extends ConsumerWidget {
  final GroupMember member;
  const _MemberTile({required this.member});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupControllerProvider);
    final accent = Theme.of(context).colorScheme.primary;
    final color = _roleColor(member.role, accent);
    final isMe = member.id == state.memberId;
    final quality = member.syncQuality;
    final subtitle = [
      member.role.label,
      if (state.session!.zones.length > 1) member.zone,
      if (!member.connected) 'reconnecting',
      if (member.connected && member.syncErrorMs != null)
        '±${member.syncErrorMs!.abs()} ms',
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      onTap: state.isHost ? () => _openMemberSheet(context, ref, member) : null,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.14),
          border: Border.all(
              color: color.withValues(alpha: member.connected ? 0.9 : 0.3)),
        ),
        child: Center(
          child: Text(_roleGlyph(member.role),
              style: MaybeText.eyebrow
                  .copyWith(color: color, fontSize: 13, letterSpacing: 0.5)),
        ),
      ),
      title: Row(
        children: [
          Flexible(
              child: Text(isMe ? '${member.name} (you)' : member.name,
                  overflow: TextOverflow.ellipsis)),
          if (member.isHost) ...[
            const SizedBox(width: 8),
            const MetaPill('HOST'),
          ],
        ],
      ),
      subtitle: Text(subtitle, style: MaybeText.meta),
      trailing: Tooltip(
        message: quality.label,
        child: Container(
          width: 10,
          height: 10,
          decoration:
              BoxDecoration(shape: BoxShape.circle, color: _syncColor(quality)),
        ),
      ),
    );
  }
}

Future<void> _openMemberSheet(
    BuildContext context, WidgetRef ref, GroupMember member) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: MaybeColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      final state = ref.watch(groupControllerProvider);
      final m = state.session?.member(member.id) ?? member;
      final controller = ref.read(groupControllerProvider.notifier);
      final accent = Theme.of(ctx).colorScheme.primary;
      final isMe = m.id == state.memberId;
      final zones = state.session?.zones ?? const [];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.name,
                  style: const TextStyle(
                      fontFamily: MaybeFonts.serif,
                      fontSize: 28,
                      color: MaybeColors.paper)),
              const SizedBox(height: 16),
              Text('ROLE', style: MaybeText.eyebrow),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in SpeakerRole.values)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: m.role == r,
                      selectedColor:
                          _roleColor(r, accent).withValues(alpha: 0.25),
                      onSelected: (_) => controller.setRole(m.id, r),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(m.role.description, style: MaybeText.meta),
              const SizedBox(height: 20),
              Text('VOLUME', style: MaybeText.eyebrow),
              Slider(
                value: m.volume,
                onChanged: (_) {},
                onChangeEnd: (v) => controller.setMemberVolume(m.id, v),
              ),
              if (zones.length > 1) ...[
                Text('ZONE', style: MaybeText.eyebrow),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final z in zones)
                      ChoiceChip(
                        label: Text(z.name),
                        selected: m.zone == z.name,
                        onSelected: (_) =>
                            controller.setMemberZone(m.id, z.name),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (!isMe)
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: m.connected
                          ? () {
                              controller.makeHost(m.id);
                              Navigator.pop(ctx);
                            }
                          : null,
                      icon: const Icon(Icons.star_outline_rounded),
                      label: const Text('Make host'),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                          foregroundColor: MaybeColors.error),
                      onPressed: () {
                        controller.kick(m.id);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.person_remove_outlined),
                      label: const Text('Remove'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    }),
  );
}

class _ZonesRow extends ConsumerWidget {
  const _ZonesRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zones = ref.watch(groupControllerProvider
        .select((s) => s.session?.zones ?? const <GroupZone>[]));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('ZONES', style: MaybeText.eyebrow),
          for (final z in zones)
            ActionChip(
              label:
                  Text(z.delayMs > 0 ? '${z.name} · +${z.delayMs} ms' : z.name),
              onPressed: () => _editZone(context, ref, z),
            ),
          ActionChip(
            avatar: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Zone'),
            onPressed: () => _editZone(context, ref, null),
          ),
        ],
      ),
    );
  }
}

/// A zone is a group of phones in one place (say, "Tent" and "Car") with
/// its own volume and an optional delay.
Future<void> _editZone(
    BuildContext context, WidgetRef ref, GroupZone? zone) async {
  final name = TextEditingController(text: zone?.name ?? '');
  var volume = zone?.volume ?? 1.0;
  var delay = (zone?.delayMs ?? 0).toDouble();
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(zone == null ? 'New zone' : 'Zone'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: name,
              enabled: zone == null,
              maxLength: 30,
              decoration:
                  const InputDecoration(labelText: 'Name', hintText: 'Tent'),
            ),
            Text('Volume ${(volume * 100).round()}%', style: MaybeText.meta),
            Slider(value: volume, onChanged: (v) => setState(() => volume = v)),
            Text('Delay ${delay.round()} ms', style: MaybeText.meta),
            Slider(
                value: delay,
                max: 500,
                divisions: 50,
                onChanged: (v) => setState(() => delay = v)),
            Text('Delay helps when this zone is far from the others.',
                style: MaybeText.meta),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    ),
  );
  final n = name.text.trim();
  name.dispose();
  if (saved == true && n.isNotEmpty) {
    ref
        .read(groupControllerProvider.notifier)
        .upsertZone(n, volume: volume, delayMs: delay.round());
  }
}

class _MySyncCard extends ConsumerWidget {
  const _MySyncCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupControllerProvider);
    final controller = ref.read(groupControllerProvider.notifier);
    final q = state.syncQuality;
    final text = Theme.of(context).textTheme;

    Widget stat(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: MaybeText.eyebrow.copyWith(fontSize: 10)),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      fontFamily: MaybeFonts.mono,
                      fontSize: 15,
                      color: MaybeColors.paper)),
            ],
          ),
        );

    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('This phone', style: text.titleLarge)),
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: _syncColor(q))),
              const SizedBox(width: 6),
              Text(q.label,
                  style: MaybeText.meta.copyWith(color: MaybeColors.paperDim)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              stat(
                  'OFF BY',
                  state.syncErrorMs == null
                      ? '—'
                      : '${state.syncErrorMs!.abs().toStringAsFixed(0)} ms'),
              stat('NETWORK', '${state.rttMs} ms'),
              stat('CLOCK',
                  '${state.clockOffsetMs >= 0 ? '+' : ''}${state.clockOffsetMs.toStringAsFixed(0)} ms'),
            ],
          ),
          const SizedBox(height: 18),
          Text('SPEAKER DELAY', style: MaybeText.eyebrow),
          const SizedBox(height: 4),
          Text(
            'If this phone sounds late (Bluetooth headphones, a car stereo), move it earlier until it lines up.',
            style: text.bodySmall?.copyWith(color: MaybeColors.muted),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Play 10 ms earlier',
                onPressed: () => controller.setLatency(state.latencyMs + 10),
                icon: const Icon(Icons.fast_rewind_rounded),
              ),
              Expanded(
                child: Slider(
                  min: -200,
                  max: 400,
                  divisions: 60,
                  value: state.latencyMs.clamp(-200, 400).toDouble(),
                  label: '${state.latencyMs} ms',
                  onChanged: (v) =>
                      controller.setLatency(v.round(), commit: false),
                  onChangeEnd: (v) => controller.setLatency(v.round()),
                ),
              ),
              IconButton(
                tooltip: 'Play 10 ms later',
                onPressed: () => controller.setLatency(state.latencyMs - 10),
                icon: const Icon(Icons.fast_forward_rounded),
              ),
            ],
          ),
          Center(
            child: Text(
              state.latencyMs == 0
                  ? 'No adjustment'
                  : '${state.latencyMs.abs()} ms ${state.latencyMs > 0 ? 'earlier' : 'later'}',
              style: MaybeText.meta,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueSection extends ConsumerWidget {
  final GroupSession session;
  final bool isHost;
  const _QueueSection({required this.session, required this.isHost});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(groupControllerProvider.notifier);
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('Up next',
            actionLabel: isHost && session.queue.isNotEmpty ? 'Replace' : null,
            onAction: () {
          final queue = ref.read(queueProvider).valueOrNull ?? const [];
          final index = ref.read(queueIndexProvider).valueOrNull ?? 0;
          controller.setQueue(queue, startIndex: index < 0 ? 0 : index);
        }),
        if (session.queue.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('The queue is empty.', style: MaybeText.meta),
          ),
        for (var i = 0; i < session.queue.length; i++)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            onTap: isHost ? () => controller.jumpTo(i) : null,
            leading: CoverArt(
                url: session.queue[i].artUrl,
                seed: session.queue[i].id,
                size: 44,
                radius: 8),
            title: Text(
              session.queue[i].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: i == session.playback.trackIndex ? accent : null),
            ),
            subtitle: Text(session.queue[i].artist,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: isHost
                ? IconButton(
                    tooltip: 'Remove from queue',
                    onPressed: () => controller.removeFromQueue(i),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : Text(_fmt(session.queue[i].durationMs),
                    style: MaybeText.meta),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final Widget child;
  const _Section({required this.child});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20), child: child);
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Banner({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
