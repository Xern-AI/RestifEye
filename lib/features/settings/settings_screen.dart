// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../exercises/exercises_screen.dart';
import '../plans/plans.dart';
import '../../app/brand.dart';
import '../../app/version.dart';
import '../../core/models/break_config.dart';
import '../../core/models/exercise.dart';
import '../../platform/interfaces/tray_support.dart';
import '../../services/providers.dart';

/// All break configuration. Every change applies immediately (engine
/// timers restart) and persists to disk.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(breakConfigProvider);
    final notifier = ref.read(breakConfigProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Settings',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            const _SectionHeader('Eye breaks'),
            _DurationTile(
              title: 'Interval',
              value: config.microInterval,
              min: const Duration(minutes: 10),
              max: const Duration(minutes: 60),
              step: const Duration(minutes: 5),
              onChanged: (d) =>
                  notifier.update(config.copyWith(microInterval: d)),
            ),
            _DurationTile(
              title: 'Length',
              value: config.microDuration,
              min: const Duration(seconds: 20),
              max: const Duration(seconds: 60),
              step: const Duration(seconds: 10),
              onChanged: (d) =>
                  notifier.update(config.copyWith(microDuration: d)),
            ),
            const _SectionHeader('Long breaks'),
            _DurationTile(
              title: 'Interval',
              value: config.longInterval,
              min: const Duration(minutes: 30),
              max: const Duration(minutes: 120),
              step: const Duration(minutes: 10),
              onChanged: (d) =>
                  notifier.update(config.copyWith(longInterval: d)),
            ),
            _DurationTile(
              title: 'Length',
              value: config.longDuration,
              min: const Duration(minutes: 3),
              max: const Duration(minutes: 15),
              step: const Duration(minutes: 1),
              onChanged: (d) =>
                  notifier.update(config.copyWith(longDuration: d)),
            ),
            const _SectionHeader('Snoozing & skipping'),
            ListTile(
              leading: const Icon(Icons.snooze_outlined),
              title: const Text('Snoozes per break'),
              subtitle: Text(
                config.snoozeBudget == 0
                    ? 'None — every break is strict'
                    : '${config.snoozeBudget} × '
                          '${config.snoozeLength.inMinutes} min',
              ),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('0')),
                  ButtonSegment(value: 1, label: Text('1')),
                  ButtonSegment(value: 3, label: Text('3')),
                  ButtonSegment(value: 5, label: Text('5')),
                ],
                selected: {config.snoozeBudget},
                onSelectionChanged: (selection) => notifier.update(
                  config.copyWith(snoozeBudget: selection.first),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.skip_next_outlined),
              title: const Text('Skips in a row'),
              subtitle: Text(
                config.skipBudget == 0
                    ? 'Breaks can never be skipped from the notification'
                    : 'Skip up to ${config.skipBudget} consecutive '
                          'break${config.skipBudget == 1 ? '' : 's'} from '
                          'the notification',
              ),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('0')),
                  ButtonSegment(value: 1, label: Text('1')),
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 3, label: Text('3')),
                ],
                selected: {config.skipBudget},
                onSelectionChanged: (selection) => notifier.update(
                  config.copyWith(skipBudget: selection.first),
                ),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.lock_clock_outlined),
              title: const Text('Strict mode'),
              subtitle: const Text(
                'Once snoozes run out, the break takes the screen until done',
              ),
              value: config.strictMode,
              onChanged: (v) => notifier.update(config.copyWith(strictMode: v)),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.fullscreen_outlined),
              title: const Text('Full-screen breaks'),
              subtitle: const Text(
                'Take over the whole screen during a break. '
                'Strict breaks always do.',
              ),
              value:
                  ref.watch(generalSettingsProvider).value?.fullscreenOverlay ??
                  true,
              onChanged: (v) => ref
                  .read(generalSettingsProvider.notifier)
                  .setFullscreenOverlay(v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.movie_outlined),
              title: const Text('Pause for video'),
              subtitle: const Text(
                'Hold breaks while a full-screen video or presentation is '
                'playing, and resume when it ends. Background music keeps '
                'breaks running.',
              ),
              value:
                  ref.watch(generalSettingsProvider).value?.pauseDuringMedia ??
                  true,
              onChanged: (v) => ref
                  .read(generalSettingsProvider.notifier)
                  .setPauseDuringMedia(v),
            ),
            _MeetingCapTile(config: config, onChanged: notifier.update),
            const _SectionHeader('Exercises'),
            const _IntensityTile(),
            SwitchListTile(
              secondary: const Icon(Icons.sports_gymnastics_outlined),
              title: const Text('Weight-lifting exercises'),
              subtitle: const Text(
                'Include dumbbell exercises during movement breaks and in the '
                'exercise list',
              ),
              value:
                  ref.watch(generalSettingsProvider).value?.weightLifting ??
                  false,
              onChanged: (v) => ref
                  .read(generalSettingsProvider.notifier)
                  .setWeightLifting(v),
            ),
            const _AllExercisesTile(),
            const _SectionHeader('Work hours'),
            _WorkHoursTile(config: config, onChanged: notifier.update),
            _WorkDaysTile(config: config, onChanged: notifier.update),
            const _SectionHeader('General'),
            SwitchListTile(
              secondary: const Icon(Icons.volume_up_outlined),
              title: const Text('Sounds'),
              subtitle: const Text(
                'Play a sound for break warnings, and when a break '
                'starts and ends',
              ),
              value: ref.watch(generalSettingsProvider).value?.sounds ?? true,
              onChanged: (v) =>
                  ref.read(generalSettingsProvider.notifier).setSounds(v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.sentiment_satisfied_outlined),
              title: const Text('Expressive tray icon'),
              subtitle: const Text(
                'Let the tray icon\'s face and colour reflect how your day '
                'is going. Hover it to read what it means.',
              ),
              value:
                  ref.watch(generalSettingsProvider).value?.moodIndicator ??
                  true,
              onChanged: (v) => ref
                  .read(generalSettingsProvider.notifier)
                  .setMoodIndicator(v),
            ),
            const _TrayTile(),
            SwitchListTile(
              secondary: const Icon(Icons.rocket_launch_outlined),
              title: const Text('Start at login'),
              value:
                  ref.watch(generalSettingsProvider).value?.autostart ?? false,
              onChanged: (v) =>
                  ref.read(generalSettingsProvider.notifier).setAutostart(v),
            ),
            if (ref.watch(updateCheckAvailableProvider))
              SwitchListTile(
                secondary: const Icon(Icons.system_update_alt_outlined),
                title: const Text('Check for updates weekly'),
                subtitle: const Text(
                  'The only network request RestifEye ever makes',
                ),
                value:
                    ref.watch(generalSettingsProvider).value?.updateCheck ??
                    true,
                onChanged: (v) => ref
                    .read(generalSettingsProvider.notifier)
                    .setUpdateCheck(v),
              ),
            const _SectionHeader('About'),
            const PlanSettingsTile(),
            ListTile(
              leading: const Icon(Icons.tag_outlined),
              title: const Text('Version'),
              subtitle: Text(
                appBuild == null ? appVersion : '$appVersion (build $appBuild)',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.apps_outlined),
              title: const Text('Made by ${Brand.vendor}'),
              subtitle: const Text('More apps at xernaitech.com'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () =>
                  ref.read(linkOpenerProvider)(Uri.parse(Brand.vendorSite)),
            ),
            AboutListTile(
              icon: const Icon(Icons.info_outlined),
              applicationName: Brand.appName,
              applicationVersion: appVersion,
              applicationLegalese:
                  '© 2026 ${Brand.vendor} · PolyForm Shield 1.0.0',
            ),
          ],
        ),
      ),
    );
  }
}

/// Tray icon health, and a one-click fix when the desktop needs one.
///
/// GNOME has no status area of its own: the top-right corner next to battery
/// and wi-fi is only reachable through a shell extension that hosts
/// StatusNotifierItems. Our icon registers correctly and is simply drawn by
/// nobody. Rather than bury that in a FAQ, name the exact extension and offer
/// to switch it on — GNOME exposes EnableExtension over D-Bus, so this needs
/// no terminal and no logout.
class _TrayTile extends ConsumerWidget {
  const _TrayTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(trayStatusProvider);
    final scheme = Theme.of(context).colorScheme;

    final support = status.value;
    final busy = status.isLoading;
    final name = support?.extensionName ?? 'the AppIndicator extension';

    final (subtitle, action) = switch (support?.state) {
      TrayState.working => (
        'Showing in ${support?.location ?? 'the top bar'}',
        null,
      ),
      TrayState.extensionDisabled => (
        'Needs the “$name” GNOME extension, which you already have '
            'installed — it is just switched off',
        'Enable',
      ),
      TrayState.extensionMissing => (
        'GNOME has no tray of its own. Install the “$name” extension to '
            'show one.',
        'Install',
      ),
      TrayState.unavailable => (
        'This desktop has no status area RestifEye can use',
        null,
      ),
      null => ('Checking…', null),
    };

    return ListTile(
      leading: Icon(
        support?.state == TrayState.working
            ? Icons.check_circle_outlined
            : Icons.info_outlined,
        color: support?.state == TrayState.working ? scheme.primary : null,
      ),
      title: const Text('Tray icon'),
      subtitle: Text(subtitle),
      isThreeLine: action != null,
      trailing: action == null
          ? null
          : FilledButton.tonal(
              onPressed: busy
                  ? null
                  : () => ref.read(trayStatusProvider.notifier).enable(),
              child: busy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(action),
            ),
    );
  }
}

/// How demanding an exercise the user is willing to be shown.
///
/// A ceiling rather than a preference: the point is that heavier exercises
/// are impossible in some rooms, and an overlay suggesting the impossible
/// teaches people to dismiss overlays.
class _AllExercisesTile extends ConsumerWidget {
  const _AllExercisesTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weightLifting =
        ref.watch(generalSettingsProvider).value?.weightLifting ?? false;
    final count = exerciseDeck
        .where((e) => weightLifting || !e.weightLifting)
        .length;
    return ListTile(
      leading: const Icon(Icons.view_list_outlined),
      title: const Text('All exercises'),
      subtitle: Text(
        weightLifting
            ? 'Browse all $count exercises, including weight lifting'
            : 'Browse all $count built-in exercises',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const ExercisesScreen())),
    );
  }
}

class _IntensityTile extends ConsumerWidget {
  const _IntensityTile();

  static const _labels = {
    ExerciseIntensity.soft: ('Seated only', 'Nothing anyone would notice'),
    ExerciseIntensity.medium: (
      'Up to stretches',
      'Standing stretches and a walk',
    ),
    ExerciseIntensity.heavy: (
      'Anything',
      'Adds floor work and cardio — squats, planks, skipping',
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value =
        ref.watch(generalSettingsProvider).value?.maxIntensity ??
        ExerciseIntensity.medium;
    return ListTile(
      leading: const Icon(Icons.fitness_center_outlined),
      title: const Text('Most demanding exercise'),
      subtitle: Text(_labels[value]!.$2),
      trailing: SegmentedButton<ExerciseIntensity>(
        segments: [
          for (final entry in _labels.entries)
            ButtonSegment(value: entry.key, label: Text(entry.value.$1)),
        ],
        selected: {value},
        onSelectionChanged: (s) =>
            ref.read(generalSettingsProvider.notifier).setMaxIntensity(s.first),
      ),
    );
  }
}

class _MeetingCapTile extends StatelessWidget {
  const _MeetingCapTile({required this.config, required this.onChanged});

  final BreakConfig config;
  final ValueChanged<BreakConfig> onChanged;

  static const _options = <int?>[null, 15, 30, 60];

  @override
  Widget build(BuildContext context) {
    final cap = config.deferCap;
    final minutes = cap?.inMinutes;
    final selected = _options.contains(minutes) ? minutes : null;
    return ListTile(
      leading: const Icon(Icons.groups_outlined),
      title: const Text('Meeting pause limit'),
      subtitle: Text(
        cap == null
            ? 'Wait for the whole meeting while mic, camera, or Do Not '
                  'Disturb is active'
            : 'Force a break after ${cap.inMinutes} min even if a call is '
                  'still active',
      ),
      trailing: SegmentedButton<int?>(
        segments: const [
          ButtonSegment(value: null, label: Text('No limit')),
          ButtonSegment(value: 15, label: Text('15m')),
          ButtonSegment(value: 30, label: Text('30m')),
          ButtonSegment(value: 60, label: Text('60m')),
        ],
        selected: {selected},
        onSelectionChanged: (selection) {
          final m = selection.first;
          onChanged(
            config.copyWith(deferCap: m == null ? null : Duration(minutes: m)),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

/// Slider over a duration range with step increments.
class _DurationTile extends StatelessWidget {
  const _DurationTile({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String title;
  final Duration value;
  final Duration min;
  final Duration max;
  final Duration step;
  final ValueChanged<Duration> onChanged;

  String _label(Duration d) =>
      d.inMinutes >= 1 ? '${d.inMinutes} min' : '${d.inSeconds} s';

  @override
  Widget build(BuildContext context) {
    final divisions = (max - min).inSeconds ~/ step.inSeconds;
    final clamped = value < min
        ? min
        : value > max
        ? max
        : value;
    return ListTile(
      title: Row(
        children: [
          Expanded(child: Text(title)),
          Text(_label(clamped), style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
      subtitle: Slider(
        value: clamped.inSeconds.toDouble(),
        min: min.inSeconds.toDouble(),
        max: max.inSeconds.toDouble(),
        divisions: divisions,
        onChanged: (seconds) => onChanged(Duration(seconds: seconds.round())),
      ),
    );
  }
}

class _WorkHoursTile extends StatelessWidget {
  const _WorkHoursTile({required this.config, required this.onChanged});

  final BreakConfig config;
  final ValueChanged<BreakConfig> onChanged;

  String _fmt(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pick(BuildContext context, {required bool start}) async {
    final initial = start ? config.workStartMinutes : config.workEndMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    onChanged(
      start
          ? config.copyWith(workStartMinutes: minutes)
          : config.copyWith(workEndMinutes: minutes),
    );
  }

  void _reset() => onChanged(
    config.copyWith(
      workStartMinutes: BreakConfig.defaultWorkStartMinutes,
      workEndMinutes: BreakConfig.defaultWorkEndMinutes,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final allDay = config.isAllDay;
    return ListTile(
      leading: const Icon(Icons.schedule_outlined),
      title: const Text('Active window'),
      subtitle: Text(
        allDay
            ? 'All day'
            : '${_fmt(config.workStartMinutes)} – '
                  '${_fmt(config.workEndMinutes)}',
      ),
      trailing: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton(
            onPressed: () => _pick(context, start: true),
            child: Text('From ${_fmt(config.workStartMinutes % (24 * 60))}'),
          ),
          OutlinedButton(
            onPressed: () => _pick(context, start: false),
            child: Text('To ${_fmt(config.workEndMinutes % (24 * 60))}'),
          ),
          IconButton(
            onPressed: allDay ? null : _reset,
            icon: const Icon(Icons.restore),
            tooltip: 'Reset to all day',
          ),
        ],
      ),
    );
  }
}

class _WorkDaysTile extends StatelessWidget {
  const _WorkDaysTile({required this.config, required this.onChanged});

  final BreakConfig config;
  final ValueChanged<BreakConfig> onChanged;

  static const _labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (var day = 1; day <= 7; day++)
            FilterChip(
              label: Text(_labels[day - 1]),
              selected: config.workDays.contains(day),
              onSelected: (selected) {
                final days = {...config.workDays};
                selected ? days.add(day) : days.remove(day);
                if (days.isEmpty) return; // at least one active day
                onChanged(config.copyWith(workDays: days));
              },
            ),
        ],
      ),
    );
  }
}
