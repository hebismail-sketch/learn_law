import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/ads/ad_mob_service.dart';
import '../../../../core/app_backend.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/injection_container.dart';
import '../../../../core/sync/local_data_source.dart';
import '../../../../core/sync/sync_types.dart';
import '../../../../core/sync/sync_refresh_listener.dart';
import '../../domain/entities/subcategory_entity.dart';
import '../../domain/entities/legal_case_entity.dart';
import '../bloc/legal_cubit.dart';
import '../bloc/legal_state.dart';
import '../widgets/legal_browse_header.dart';
import '../widgets/legal_case_favorite_button.dart';
import '../widgets/roadmap_list_tile.dart';
import '../widgets/starry_background.dart';
import 'case_roadmap_screen.dart';
import 'admin_edit_case_screen.dart';

class LegalCasesScreen extends StatefulWidget {
  final SubcategoryEntity subcategory;
  final String categoryName;

  const LegalCasesScreen({
    super.key,
    required this.subcategory,
    required this.categoryName,
  });

  @override
  State<LegalCasesScreen> createState() => _LegalCasesScreenState();
}

class _LegalCasesScreenState extends State<LegalCasesScreen> {
  bool _isAdminUser = false;

  SubcategoryEntity get subcategory => widget.subcategory;
  String get categoryName => widget.categoryName;

  /// The admin menu is a per-session decision, so it is re-checked whenever
  /// the app comes back to this screen: a session can expire or be revoked
  /// while the phone sits in the background.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _loadAdminState);
    _loadAdminState();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  // Check if current user is the authorized administrator
  Future<void> _loadAdminState() async {
    final isAdmin = await sl<AppBackendRegistry>().adminAccessAllowed;
    if (!mounted) return;
    setState(() => _isAdminUser = isAdmin);
  }

  Future<bool> _isAdmin() {
    return sl<AppBackendRegistry>().currentUserIsAdmin;
  }

  // Delete case and all associated steps with confirmation dialog
  Future<void> _deleteCase(
    BuildContext context,
    LegalCaseEntity legalCase,
  ) async {
    if (!await _isAdmin()) return;
    if (!context.mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('تأكيد حذف القضية', textAlign: TextAlign.right),
        content: Text(
          'هل أنت متأكد من حذف قضية "${legalCase.name}" وجميع خطواتها نهائياً؟',
          textAlign: TextAlign.right,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text(
              'حذف نهائي',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // Soft delete via the local database, which also soft deletes the steps
      // and queues one operation per row so other devices learn about it.
      await sl<LocalDataSource>().deleteLegalCase(id: legalCase.id);
      final sync = await sl<AppBackendRegistry>().syncManager.sync();

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم حفظ الحذف.')));
        if (sync.status != SyncStatus.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'تم حفظ الحذف على الجهاز، وستتم مزامنته عند عودة الاتصال.',
                textAlign: TextAlign.right,
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        // Refresh the legal cases list
        context.read<LegalCubit>().fetchLegalCases(subcategory.id);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'حدث خطأ أثناء الحذف. حاول مجددًا.',
              textAlign: TextAlign.right,
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return rebuildWithAppTheme(
      (context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.appBar,
          foregroundColor: AppColors.textPrimary,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 76,
          title: LegalBrowseHeaderTitle(
            title: subcategory.name,
            subtitle: 'اختر الدعوى التي تريد الاطلاع عليها',
          ),
          centerTitle: true,
          titleSpacing: 8,
          elevation: 0,
          actions: const [ThemeToggleButton()],
        ),
        body: StarryBackground(
          child: Column(
            children: [
              const LegalBrowseBanner(
                title: 'كل دعوى لها طريق واضح',
                subtitle: 'اختر الدعوى المناسبة لتتعرف على خطواتها وإجراءاتها',
              ),
              Expanded(
                child: SyncRefreshListener(
                  onSyncComplete: () => context
                      .read<LegalCubit>()
                      .refreshLegalCases(subcategory.id),
                  child: BlocBuilder<LegalCubit, LegalState>(
                    builder: (context, state) {
                      if (state is LegalLoading) {
                        return Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        );
                      } else if (state is LegalCasesLoaded) {
                        final cases = state.legalCases;
                        if (cases.isEmpty) {
                          return Center(
                            child: Text(
                              'لا توجد قضايا مضافة في هذا القسم',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          );
                        }
                        return ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          itemCount: cases.length,
                          itemBuilder: (context, index) {
                            final legalCase = cases[index];
                            return RoadmapListTile(
                              title: legalCase.name,
                              subtitle: legalCase.description,
                              index: index,
                              icon: Icons.gavel_rounded,
                              actions: [
                                LegalCaseFavoriteButton(legalCase: legalCase),
                                if (_isAdminUser) ...[
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppThemeController.isLight.value
                                          ? AppColors.danger
                                          : const Color(0xFFF87171),
                                    ),
                                    tooltip: 'حذف القضية',
                                    onPressed: () =>
                                        _deleteCase(context, legalCase),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.edit_note_rounded,
                                      color: AppColors.primary,
                                    ),
                                    tooltip: 'تعديل القضية وخطواتها',
                                    onPressed: () async {
                                      final updated =
                                          await Navigator.push<bool>(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  AdminEditCaseScreen(
                                                    legalCase: legalCase,
                                                  ),
                                            ),
                                          );
                                      if (updated == true && context.mounted) {
                                        context
                                            .read<LegalCubit>()
                                            .fetchLegalCases(subcategory.id);
                                      }
                                    },
                                  ),
                                ],
                              ],
                              onTap: () {
                                AdMobService.pushWithInterstitial(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BlocProvider(
                                      create: (_) => sl<LegalCubit>(),
                                      child: CaseRoadmapScreen(
                                        legalCase: legalCase,
                                        categoryId: subcategory.categoryId,
                                        categoryName: categoryName,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      } else if (state is LegalError) {
                        return Center(
                          child: Text(
                            'حدث خطأ: ${state.message}',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 16.0,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
