// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/break_kind.dart';
import '../../core/models/exercise.dart';
import '../../services/providers.dart';
import 'exercise_figure.dart';

enum _ExerciseFilter { all, eye, movement, weights }

/// Catalog of built-in exercises. Weight-lifting exercises appear only when
/// enabled in Settings; individual exercises can be muted or re-enabled here.
class ExercisesScreen extends ConsumerStatefulWidget {
  const ExercisesScreen({super.key});

  @override
  ConsumerState<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends ConsumerState<ExercisesScreen> {
  _ExerciseFilter _filter = _ExerciseFilter.all;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(generalSettingsProvider).value;
    final weightLifting = settings?.weightLifting ?? false;
    final maxIntensity = settings?.maxIntensity ?? ExerciseIntensity.medium;
    final optOuts =
        ref.watch(exerciseOptOutsProvider).value ?? const <String>{};

    final activeFilter = !weightLifting && _filter == _ExerciseFilter.weights
        ? _ExerciseFilter.all
        : _filter;

    final visible = exerciseDeck.where((e) {
      if (!weightLifting && e.weightLifting) return false;
      return switch (activeFilter) {
        _ExerciseFilter.all => true,
        _ExerciseFilter.eye => e.tier == BreakKind.micro,
        _ExerciseFilter.movement => e.tier == BreakKind.long,
        _ExerciseFilter.weights => e.weightLifting,
      };
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('All exercises')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 2 : 1;
            final rows = (visible.length / columns).ceil();
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    AppTokens.spaceSm,
                    AppTokens.spaceLg,
                    AppTokens.spaceMd,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceSm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _FilterChip(
                          label: 'All',
                          selected: activeFilter == _ExerciseFilter.all,
                          onSelected: () =>
                              setState(() => _filter = _ExerciseFilter.all),
                        ),
                        _FilterChip(
                          label: 'Eye breaks',
                          selected: activeFilter == _ExerciseFilter.eye,
                          onSelected: () =>
                              setState(() => _filter = _ExerciseFilter.eye),
                        ),
                        _FilterChip(
                          label: 'Movement',
                          selected: activeFilter == _ExerciseFilter.movement,
                          onSelected: () => setState(
                            () => _filter = _ExerciseFilter.movement,
                          ),
                        ),
                        if (weightLifting)
                          _FilterChip(
                            label: 'Weight lifting',
                            selected: activeFilter == _ExerciseFilter.weights,
                            onSelected: () => setState(
                              () => _filter = _ExerciseFilter.weights,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    0,
                    AppTokens.spaceLg,
                    AppTokens.spaceLg,
                  ),
                  sliver: SliverList.builder(
                    itemCount: rows,
                    itemBuilder: (context, rowIndex) {
                      final first = rowIndex * columns;
                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppTokens.spaceMd,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _ExerciseCard(
                                exercise: visible[first],
                                included: !optOuts.contains(visible[first].id),
                                withinCeiling: visible[first].intensity
                                    .allowedBy(maxIntensity),
                                onToggle: (enabled) => ref
                                    .read(exerciseOptOutsProvider.notifier)
                                    .setMuted(
                                      visible[first].id,
                                      muted: !enabled,
                                    ),
                              ),
                            ),
                            if (columns == 2) ...[
                              const SizedBox(width: AppTokens.spaceMd),
                              Expanded(
                                child: first + 1 < visible.length
                                    ? _ExerciseCard(
                                        exercise: visible[first + 1],
                                        included: !optOuts.contains(
                                          visible[first + 1].id,
                                        ),
                                        withinCeiling: visible[first + 1]
                                            .intensity
                                            .allowedBy(maxIntensity),
                                        onToggle: (enabled) => ref
                                            .read(
                                              exerciseOptOutsProvider.notifier,
                                            )
                                            .setMuted(
                                              visible[first + 1].id,
                                              muted: !enabled,
                                            ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.included,
    required this.withinCeiling,
    required this.onToggle,
  });

  final Exercise exercise;
  final bool included;
  final bool withinCeiling;
  final ValueChanged<bool> onToggle;

  static String _intensityLabel(ExerciseIntensity intensity) =>
      switch (intensity) {
        ExerciseIntensity.soft => 'Seated',
        ExerciseIntensity.medium => 'Standing',
        ExerciseIntensity.heavy => 'Active / floor',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: included ? null : scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(AppTokens.spaceSm),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Opacity(
                opacity: included ? 1.0 : 0.45,
                child: ExerciseFigure(art: exercise.art, size: 88),
              ),
            ),
            const SizedBox(width: AppTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          exercise.name,
                          style: textTheme.titleMedium?.copyWith(
                            color: included ? null : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Semantics(
                        label: 'Include ${exercise.name}',
                        child: Switch(value: included, onChanged: onToggle),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceXs),
                  Wrap(
                    spacing: AppTokens.spaceXs,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      _Badge(
                        label: exercise.tier == BreakKind.micro
                            ? 'Eye'
                            : 'Movement',
                        background: scheme.secondaryContainer,
                        foreground: scheme.onSecondaryContainer,
                      ),
                      _Badge(
                        label: _intensityLabel(exercise.intensity),
                        background: scheme.surfaceContainerHighest,
                        foreground: scheme.onSurfaceVariant,
                      ),
                      if (exercise.weightLifting)
                        _Badge(
                          label: 'Weight lifting',
                          background: scheme.primaryContainer,
                          foreground: scheme.onPrimaryContainer,
                        ),
                      if (!withinCeiling)
                        _Badge(
                          label: 'Above intensity limit',
                          background: scheme.tertiaryContainer,
                          foreground: scheme.onTertiaryContainer,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  for (final (i, step) in exercise.steps.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '${i + 1}. $step',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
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

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}
