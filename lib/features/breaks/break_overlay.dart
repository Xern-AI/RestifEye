// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/brand.dart';
import '../../app/formats.dart';
import '../../app/theme.dart';
import '../../core/engine/phase.dart';
import '../../core/models/break_kind.dart';
import '../../services/break_session.dart';
import '../../services/providers.dart';
import '../exercises/exercise_figure.dart';
import 'hold_to_skip.dart';

/// Break takeover screen: exercise, countdown ring, and the logged
/// hold-to-skip escape. Snoozing and skipping live in the pre-break
/// notification — once the overlay is up, the break has begun.
class BreakOverlay extends ConsumerWidget {
  const BreakOverlay({super.key, required this.phase});

  final InBreak phase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final exercise = ref.watch(breakSessionProvider);
    final engine = ref.watch(engineServiceProvider).engine;
    final total = engine.config.breakDuration(phase.kind);
    final progress = total.inMilliseconds == 0
        ? 0.0
        : 1 - phase.remaining.inMilliseconds / total.inMilliseconds;

    return Material(
      color: scheme.surfaceContainerHighest,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 700;
            final ringSize = compact ? 196.0 : 280.0;
            final figureSize = compact ? 140.0 : 200.0;
            final sectionGap = compact ? AppTokens.spaceMd : AppTokens.spaceLg;

            return Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceLg,
                        vertical: AppTokens.spaceMd,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            phase.kind == BreakKind.micro
                                ? 'Eye break'
                                : 'Movement break',
                            style: textTheme.titleMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppTokens.spaceSm),
                          Text(
                            exercise?.name ?? 'Take a breather',
                            style: textTheme.displaySmall,
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: sectionGap),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: ringSize,
                                height: ringSize,
                                child: CircularProgressIndicator(
                                  value: progress.clamp(0.0, 1.0),
                                  strokeWidth: 6,
                                  color: scheme.primary,
                                  backgroundColor: scheme.outlineVariant,
                                  strokeCap: StrokeCap.round,
                                ),
                              ),
                              if (exercise != null)
                                ExerciseFigure(
                                  art: exercise.art,
                                  size: figureSize,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            formatCountdown(phase.remaining),
                            style: textTheme.headlineMedium?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: phase.held
                                  ? scheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                          const SizedBox(height: AppTokens.spaceXs),
                          // Reserves its own height whether or not it is
                          // showing, so the countdown does not jump when the
                          // clock stops/starts.
                          SizedBox(
                            height: 24,
                            child: phase.held
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.pause_circle_outline,
                                        size: 18,
                                        color: scheme.error,
                                      ),
                                      const SizedBox(width: AppTokens.spaceXs),
                                      Text(
                                        'Paused — this break only counts while '
                                        'you are here',
                                        style: textTheme.labelLarge?.copyWith(
                                          color: scheme.error,
                                        ),
                                      ),
                                    ],
                                  )
                                : null,
                          ),
                          SizedBox(height: sectionGap),
                          if (exercise != null)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: Column(
                                children: [
                                  for (final (i, step)
                                      in exercise.steps.indexed)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppTokens.spaceXs,
                                      ),
                                      child: Text(
                                        '${i + 1}.  $step',
                                        style: textTheme.bodyLarge,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    AppTokens.spaceSm,
                    AppTokens.spaceLg,
                    AppTokens.spaceSm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (exercise != null)
                        TextButton(
                          onPressed: () => ref
                              .read(breakSessionProvider.notifier)
                              .optOutCurrent(),
                          child: const Text("Can't do this exercise"),
                        ),
                      const SizedBox(width: AppTokens.spaceLg),
                      HoldToSkip(onConfirmed: engine.escape),
                    ],
                  ),
                ),
                const _BrandFooter(),
                SizedBox(
                  height: compact ? AppTokens.spaceSm : AppTokens.spaceMd,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BrandFooter extends ConsumerWidget {
  const _BrandFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => ref.read(linkOpenerProvider)(Uri.parse(Brand.vendorSite)),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: AppTokens.spaceXs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${Brand.appName} by ${Brand.vendor} · xernaitech.com',
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppTokens.spaceXs),
              Icon(Icons.open_in_new, size: 13, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
