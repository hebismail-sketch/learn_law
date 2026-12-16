import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_law/core/app_theme.dart';
import 'package:learn_law/core/app_backend.dart';
import 'package:learn_law/core/injection_container.dart';
import 'package:learn_law/core/sync/app_database.dart';
import 'package:learn_law/core/sync/connectivity_service.dart';
import 'package:learn_law/core/sync/sync_manager.dart';
import 'package:learn_law/core/sync/sync_types.dart';
import 'package:learn_law/features/legal_cases/domain/entities/case_step_entity.dart';
import 'package:learn_law/features/legal_cases/domain/entities/category_entity.dart';
import 'package:learn_law/features/legal_cases/domain/entities/legal_case_entity.dart';
import 'package:learn_law/features/legal_cases/domain/entities/subcategory_entity.dart';
import 'package:learn_law/features/legal_cases/domain/repositories/legal_repository.dart';
import 'package:learn_law/features/legal_cases/domain/usecases/get_case_steps_usecase.dart';
import 'package:learn_law/features/legal_cases/domain/usecases/get_categories_usecase.dart';
import 'package:learn_law/features/legal_cases/domain/usecases/get_legal_cases_usecase.dart';
import 'package:learn_law/features/legal_cases/domain/usecases/get_subcategories_usecase.dart';
import 'package:learn_law/features/legal_cases/presentation/bloc/legal_cubit.dart';
import 'package:learn_law/features/legal_cases/presentation/screens/categories_screen.dart';
import 'package:learn_law/features/legal_cases/presentation/screens/subcategories_screen.dart';
import 'package:learn_law/features/legal_cases/presentation/screens/admin_login_screen.dart';
import 'package:learn_law/features/legal_cases/presentation/state/legal_case_favorites.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:drift/native.dart';

Finder _findCircularMizanImage() {
  final mizanImage = find.byWidgetPredicate((widget) {
    if (widget is! Image) return false;
    final provider = widget.image;
    return provider is AssetImage &&
        provider.assetName == 'assets/images/mizan.png';
  });
  return find.descendant(of: find.byType(ClipOval), matching: mizanImage);
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'test-anon-key',
    );
    sl.registerSingleton(
      AppBackendRegistry(
        productionClient: Supabase.instance.client,
        reviewClient: null,
        connectivity: ConnectivityService(),
        anonKey: 'test-anon-key',
        databaseFactory: (_) => AppDatabase.forTesting(NativeDatabase.memory()),
      ),
    );
  });

  tearDownAll(() async {
    await sl<AppBackendRegistry>().dispose();
    await sl.unregister<AppBackendRegistry>();
  });

  setUp(() async {
    await (await SharedPreferences.getInstance()).clear();
    await LegalCaseFavorites.instance.initialize();
    AppThemeController.isLight.value = false;
    if (sl.isRegistered<SyncManager>()) sl.unregister<SyncManager>();
    sl.registerSingleton<SyncManager>(_FakeSyncManager());
  });
  tearDown(() async {
    AppThemeController.isLight.value = false;
    await sl.unregister<SyncManager>();
  });

  testWidgets('renders the redesigned home and supports favorites', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final circularImage = _findCircularMizanImage();
    expect(circularImage, findsOneWidget);
    expect(
      find.ancestor(of: circularImage, matching: find.byType(ColorFiltered)),
      findsNothing,
    );
    expect(find.text('دليل المحاماة'), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.text('ابدأ رحلتك في عالم'), findsOneWidget);
    expect(find.text('المحاماة'), findsOneWidget);
    expect(find.text('دعوى الأحوال الشخصية'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
    final bannerRect = tester.getRect(
      find.byKey(const ValueKey('welcome-banner')),
    );
    expect(bannerRect.height, 172);
    expect(bannerRect.width, 366);
    final categoryRect = tester.getRect(
      find.byKey(const ValueKey('home-category-card-family')),
    );
    expect(categoryRect.width, 366);
    expect(categoryRect.height, 96);
    expect(categoryRect.width, greaterThan(categoryRect.height));
    final categoryDecoration =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('home-category-card-family')),
                )
                .decoration!
            as BoxDecoration;
    expect(categoryDecoration.borderRadius, BorderRadius.zero);
    final nextCategoryRect = tester.getRect(
      find.byKey(const ValueKey('home-category-card-civil')),
    );
    expect(nextCategoryRect.top, greaterThanOrEqualTo(categoryRect.bottom));
    final bottomBar = find.byKey(const ValueKey('home-bottom-navigation-bar'));
    expect(tester.getRect(bottomBar).width, 390);
    final bottomBarDecoration =
        tester.widget<Container>(bottomBar).decoration! as BoxDecoration;
    expect(bottomBarDecoration.borderRadius, isNull);
    expect(tester.takeException(), isNull);

    final firstCategory = find.byKey(const ValueKey('home-category-family'));
    await tester.ensureVisible(firstCategory);
    await tester.pumpAndSettle();
    await tester.longPress(firstCategory);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(LegalCaseFavorites.instance.containsCategory('family'), isTrue);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('المفضلة'));
    await tester.pumpAndSettle();

    expect(find.text('دعوى الأحوال الشخصية'), findsOneWidget);
    expect(find.text('الدعاوى المدنية'), findsNothing);
    expect(find.text('اضغط مطولاً على أي تصنيف لإضافته إلى هنا'), findsNothing);
  });

  testWidgets('adapts the home to the light theme', (tester) async {
    AppThemeController.isLight.value = true;
    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final circularImage = _findCircularMizanImage();
    expect(circularImage, findsOneWidget);
    expect(
      find.ancestor(of: circularImage, matching: find.byType(ColorFiltered)),
      findsNothing,
    );
    expect(AppColors.background, AppColors.lightBackground);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps home folder size fixed on a tablet', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final categoryRect = tester.getRect(
      find.byKey(const ValueKey('home-category-card-family')),
    );
    expect(categoryRect.width, 366);
    expect(categoryRect.height, 96);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens a folder immediately without an ad prompt', (
    tester,
  ) async {
    sl.registerFactory<LegalCubit>(_createCubit);
    addTearDown(() async => sl.unregister<LegalCubit>());
    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

    final paidCategory = find.byKey(const ValueKey('home-category-card-civil'));
    await tester.ensureVisible(paidCategory);
    await tester.tap(paidCategory);
    await tester.pumpAndSettle();

    expect(find.byType(SubcategoriesScreen), findsOneWidget);
    expect(find.text('مشاهدة إعلان مكافأة'), findsNothing);
    expect(find.byIcon(Icons.play_circle_outline_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android back bubbles from the home screen to exit the app', (
    tester,
  ) async {
    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final handled = await Navigator.of(
      tester.element(find.byType(CategoriesScreen)),
    ).maybePop();

    expect(handled, isFalse);
    expect(find.byType(CategoriesScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens admin login after ten title taps', (tester) async {
    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('دليل المحاماة');
    for (var tap = 0; tap < 9; tap++) {
      await tester.tap(title);
      await tester.pump();
    }

    expect(find.byType(AdminLoginScreen), findsNothing);

    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(find.byType(AdminLoginScreen), findsOneWidget);
  });

  testWidgets('shows and removes favorited legal cases from favorites', (
    tester,
  ) async {
    final legalCase = LegalCaseEntity(
      id: 'case-1',
      subcategoryId: 'family',
      name: 'دعوى نفقة',
      description: 'إجراءات دعوى النفقة',
    );
    await tester.runAsync(() => LegalCaseFavorites.instance.toggle(legalCase));
    addTearDown(() async {
      if (LegalCaseFavorites.instance.contains(legalCase.id)) {
        await LegalCaseFavorites.instance.toggle(legalCase);
      }
    });

    final cubit = _createCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('المفضلة'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('favorite-case-case-1')), findsOneWidget);
    expect(find.text('دعوى نفقة'), findsOneWidget);
    expect(find.byTooltip('إزالة من المفضلة'), findsOneWidget);

    await tester.tap(find.byTooltip('إزالة من المفضلة'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('favorite-case-case-1')), findsNothing);
    expect(find.text('لا توجد عناصر في المفضلة بعد'), findsOneWidget);
  });
}

LegalCubit _createCubit() {
  final repository = _FakeLegalRepository();
  return LegalCubit(
    getCategoriesUseCase: GetCategoriesUseCase(repository),
    getSubcategoriesUseCase: GetSubcategoriesUseCase(repository),
    getLegalCasesUseCase: GetLegalCasesUseCase(repository),
    getCaseStepsUseCase: GetCaseStepsUseCase(repository),
  );
}

class _FakeLegalRepository implements LegalRepository {
  @override
  Future<List<CategoryEntity>> getCategories() async => [
    CategoryEntity(
      id: 'family',
      name: 'دعوى الأحوال الشخصية',
      description: 'قضايا الأسرة والزواج والطلاق والنفقة وغيرها',
    ),
    CategoryEntity(
      id: 'civil',
      name: 'الدعاوى المدنية',
      description: 'المنازعات المدنية والتعويضات',
    ),
  ];

  @override
  Future<List<SubcategoryEntity>> getSubcategories(String categoryId) async =>
      [];

  @override
  Future<List<LegalCaseEntity>> getLegalCases(String subcategoryId) async => [];

  @override
  Future<List<CaseStepEntity>> getCaseSteps(String caseId) async => [];
}

class _FakeSyncManager implements SyncManager {
  @override
  Stream<SyncStatus> get status => const Stream<SyncStatus>.empty();

  @override
  Future<SyncResult> sync() async =>
      const SyncResult(status: SyncStatus.success);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
