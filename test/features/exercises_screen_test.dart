// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restifeye/core/models/exercise.dart';
import 'package:restifeye/data/settings_repository.dart';
import 'package:restifeye/features/exercises/exercises_screen.dart';
import 'package:restifeye/features/settings/settings_screen.dart';
import 'package:restifeye/platform/fake/fake_signals.dart';
import 'package:restifeye/platform/interfaces/tray_support.dart';
import 'package:restifeye/services/exercise_picker.dart';
import 'package:restifeye/services/providers.dart';

import '../helpers/overrides.dart';

class _StubTray implements TrayHostSupport {
  @override
  Future<TraySupport> check() async => const TraySupport(TrayState.working);

  @override
  Future<TraySupport> enable() => check();
}

void main() {
  Future<ExercisePicker> pumpSettings(
    WidgetTester tester,
    TestHarness h, {
    Size size = const Size(900, 1200),
  }) async {
    final picker = ExercisePicker(random: Random(7));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(h.db),
          engineServiceProvider.overrideWithValue(h.service),
          overlayControllerProvider.overrideWithValue(h.overlay),
          seedConfigProvider.overrideWithValue(h.engine.config),
          exercisePickerProvider.overrideWithValue(picker),
          autostartProvider.overrideWithValue(FakeAutostart()),
          appLifecycleProvider.overrideWithValue(h.lifecycle),
          soundPlayerProvider.overrideWithValue(h.sounds),
          trayHostSupportProvider.overrideWithValue(_StubTray()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return picker;
  }

  testWidgets(
    'Settings toggles weight-lifting exercises and navigates to All exercises',
    (tester) async {
      final h = TestHarness();
      final picker = await pumpSettings(tester, h);
      final nonWeightCount = exerciseDeck.where((e) => !e.weightLifting).length;

      expect(picker.includeWeightLifting, isFalse);
      await tester.scrollUntilVisible(find.text('All exercises'), 300);
      expect(
        find.text('Browse all $nonWeightCount built-in exercises'),
        findsOneWidget,
      );

      await tester.tap(find.text('Weight-lifting exercises'));
      await tester.pumpAndSettle();

      expect(picker.includeWeightLifting, isTrue);
      expect(
        find.text(
          'Browse all ${exerciseDeck.length} exercises, including weight lifting',
        ),
        findsOneWidget,
      );
      expect(
        await SettingsRepository(
          h.db,
        ).getFlag(SettingsRepository.flagWeightLifting, fallback: false),
        isTrue,
      );

      await tester.tap(find.text('All exercises'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(ExercisesScreen), findsOneWidget);
      expect(find.text('Weight lifting'), findsWidgets);

      await cleanupHarness(tester, h);
    },
  );

  testWidgets(
    'ExercisesScreen hides weight lifting when disabled and shows it when enabled',
    (tester) async {
      final h = TestHarness();
      final picker = ExercisePicker(random: Random(7));
      tester.view.physicalSize = const Size(1100, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(h.db),
            engineServiceProvider.overrideWithValue(h.service),
            overlayControllerProvider.overrideWithValue(h.overlay),
            seedConfigProvider.overrideWithValue(h.engine.config),
            exercisePickerProvider.overrideWithValue(picker),
            autostartProvider.overrideWithValue(FakeAutostart()),
            appLifecycleProvider.overrideWithValue(h.lifecycle),
            soundPlayerProvider.overrideWithValue(h.sounds),
            trayHostSupportProvider.overrideWithValue(_StubTray()),
          ],
          child: const MaterialApp(home: ExercisesScreen()),
        ),
      );
      // ExercisesScreen hosts animated ExerciseFigures, so pump frames instead
      // of pumpAndSettle.
      await tester.pump();
      await tester.pump();

      expect(find.text('Weight lifting'), findsNothing);
      expect(find.text('Look far away'), findsOneWidget);

      await SettingsRepository(
        h.db,
      ).setFlag(SettingsRepository.flagWeightLifting, true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExercisesScreen)),
      );
      await container
          .read(generalSettingsProvider.notifier)
          .setWeightLifting(true);
      await tester.pump();

      expect(find.widgetWithText(ChoiceChip, 'Weight lifting'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Weight lifting'));
      await tester.pump();

      expect(find.text('Dumbbell bicep curls'), findsOneWidget);
      expect(find.text('Look far away'), findsNothing);

      // Muting an exercise in the browser updates persistence and picker.
      final toggle = find.descendant(
        of: find.ancestor(
          of: find.text('Dumbbell bicep curls'),
          matching: find.byType(Card),
        ),
        matching: find.byType(Switch),
      );
      await tester.tap(toggle);
      await tester.pump();

      expect(picker.optOuts, contains('dumbbell_bicep_curls'));
      expect(
        await SettingsRepository(h.db).loadExerciseOptOuts(),
        contains('dumbbell_bicep_curls'),
      );

      await cleanupHarness(tester, h);
    },
  );
}
