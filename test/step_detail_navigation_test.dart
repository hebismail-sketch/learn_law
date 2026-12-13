import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_law/features/legal_cases/domain/entities/case_step_entity.dart';
import 'package:learn_law/features/legal_cases/domain/entities/step_branch.dart';
import 'package:learn_law/features/legal_cases/presentation/screens/step_detail_screen.dart';

CaseStepEntity _step(int number, String title) => CaseStepEntity(
  id: 'step-$number',
  caseId: 'case-1',
  stepNumber: number,
  title: title,
  shortDescription: 'Description for $title.',
);

void main() {
  testWidgets('moves between steps without leaving the detail page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final steps = [
      _step(1, 'First step'),
      _step(2, 'Second step'),
      _step(3, 'Third step'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: StepDetailScreen(
          caseName: 'Test case',
          steps: steps,
          initialStepIndex: 0,
        ),
      ),
    );

    expect(find.text('1 من 3'), findsOneWidget);
    expect(find.text('First step'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(AppBar))),
      TextDirection.ltr,
    );
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    final headerHeight = tester
        .getSize(find.byKey(const ValueKey('step-detail-header')))
        .height;
    expect(headerHeight, greaterThan(130));
    expect(headerHeight, lessThan(180));
    expect(find.text('Test case'), findsOneWidget);

    await tester.tap(find.text('التالية'));
    await tester.pumpAndSettle();
    expect(find.text('2 من 3'), findsOneWidget);
    expect(find.text('Second step'), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(StepDetailScreen))).canPop(),
      isFalse,
    );

    await tester.tap(find.text('السابقة'));
    await tester.pumpAndSettle();

    expect(find.text('1 من 3'), findsOneWidget);
    expect(find.text('First step'), findsOneWidget);

    await tester.tap(find.text('التالية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالية'));
    await tester.pumpAndSettle();

    expect(find.text('3 من 3'), findsOneWidget);
    expect(find.text('Third step'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows each description sentence as a separate numbered item', (
    tester,
  ) async {
    final step = CaseStepEntity(
      id: 'step-1',
      caseId: 'case-1',
      stepNumber: 1,
      title: 'إجراءات تقديم الطلب',
      shortDescription: 'تبدأ المرحلة بتقديم الطلب. ثم تتم مراجعة المستندات؟',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StepDetailScreen(
          caseName: 'قضية تجريبية',
          steps: [step],
          initialStepIndex: 0,
        ),
      ),
    );

    expect(find.text('تبدأ المرحلة بتقديم الطلب.'), findsOneWidget);
    expect(find.text('ثم تتم مراجعة المستندات؟'), findsOneWidget);
    expect(find.text('قضية تجريبية'), findsOneWidget);
    expect(find.text('وصف المسار'), findsNothing);
    final sentenceStyle = tester
        .widget<Text>(find.text('تبدأ المرحلة بتقديم الطلب.'))
        .style!;
    expect(sentenceStyle.fontSize, 15.5);
    expect(sentenceStyle.color, Colors.white);
    final rightCard = tester.getRect(find.byKey(const ValueKey('step-tile-1')));
    final leftCard = tester.getRect(find.byKey(const ValueKey('step-tile-2')));
    final rightNumber = find.byKey(const ValueKey('step-number-1'));
    final leftNumber = find.byKey(const ValueKey('step-number-2'));
    final cardDecoration =
        tester
                .widget<Container>(find.byKey(const ValueKey('step-tile-1')))
                .decoration!
            as BoxDecoration;

    expect(rightCard.left, closeTo(leftCard.left, 0.1));
    expect(rightCard.right, closeTo(leftCard.right, 0.1));
    expect(tester.getRect(rightNumber).right, lessThan(rightCard.right));
    expect(tester.getRect(leftNumber).right, lessThan(leftCard.right));
    expect(cardDecoration.border, isNull);
    expect(cardDecoration.boxShadow, isNotEmpty);
    expect(
      tester.widget<Container>(rightNumber).decoration,
      isA<BoxDecoration>().having(
        (decoration) => decoration.shape,
        'shape',
        BoxShape.rectangle,
      ),
    );
    expect(
      tester
          .widget<Container>(find.byKey(const ValueKey('steps-heading-icon')))
          .decoration,
      isA<BoxDecoration>().having(
        (decoration) => decoration.borderRadius,
        'border radius',
        BorderRadius.circular(14),
      ),
    );
  });

  testWidgets('shows and updates the selected legal branch details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final step = CaseStepEntity(
      id: 'step-1',
      caseId: 'case-1',
      stepNumber: 1,
      title: 'تقديم الدعوى',
      shortDescription: '',
      branches: [
        StepBranch(
          title: 'قبول الدعوى',
          description: 'تستوفي الدعوى الشروط الشكلية والموضوعية.',
          outcome: 'acceptance',
          subSteps: ['إيداع صحيفة الدعوى لدى المحكمة.'],
        ),
        StepBranch(
          title: 'رفض الدعوى',
          description: 'تحتاج الدعوى إلى استكمال المستندات المطلوبة.',
          outcome: 'rejection',
          subSteps: ['استكمال المستندات ثم إعادة تقديم الطلب.'],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StepDetailScreen(
          caseName: 'قضية تجريبية',
          steps: [step],
          initialStepIndex: 0,
        ),
      ),
    );

    expect(
      find.text('تستوفي الدعوى الشروط الشكلية والموضوعية.'),
      findsOneWidget,
    );
    expect(find.text('إيداع صحيفة الدعوى لدى المحكمة.'), findsOneWidget);

    final rejectionBranch = find.text('رفض الدعوى').first;
    await tester.ensureVisible(rejectionBranch);
    await tester.tap(rejectionBranch);
    await tester.pumpAndSettle();

    expect(
      find.text('تحتاج الدعوى إلى استكمال المستندات المطلوبة.'),
      findsOneWidget,
    );
    expect(
      find.text('استكمال المستندات ثم إعادة تقديم الطلب.'),
      findsOneWidget,
    );
    expect(find.text('إيداع صحيفة الدعوى لدى المحكمة.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
