import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ads/ad_mob_service.dart';
import '../../../../core/ads/category_access.dart';
import '../../../../core/app_theme.dart';
import '../../../../core/injection_container.dart';
import '../../../../core/sync/local_data_source.dart';
import '../../domain/entities/legal_case_entity.dart';
import '../bloc/legal_cubit.dart';
import '../widgets/starry_background.dart';
import 'case_roadmap_screen.dart';

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key, this.rewardedAdLoader});
  final RewardedAdLoader? rewardedAdLoader;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _searchController = TextEditingController();

  List<LocalLegalCaseSearchResult> _searchResults = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Search cases on this device with debounce to avoid repeated local queries.
  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();

    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = [];
        _isLoading = false;
        _hasSearched = false;
      });
      return;
    }

    // Wait 400 milliseconds after user stops typing
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _performSearch(trimmed);
    });
  }

  void _handleBack() {
    _debounceTimer?.cancel();
    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    if (route != null && !route.isFirst) navigator.pop();
  }

  Future<void> _openCaseFromSearch(
    LocalLegalCaseSearchResult item,
    LegalCaseEntity legalCase,
  ) async {
    final canOpen = await CategoryAccess.requestAccess(
      context,
      categoryId: item.categoryId,
      categoryName: item.categoryName,
      rewardedAdLoader: widget.rewardedAdLoader,
    );
    if (!canOpen || !mounted) return;
    await AdMobService.pushWithInterstitial(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) => sl<LegalCubit>(),
          child: CaseRoadmapScreen(
            legalCase: legalCase,
            categoryId: item.categoryId,
            categoryName: item.categoryName,
          ),
        ),
      ),
    );
  }

  // Search active cases cached on this device and their active folder names.
  Future<void> _performSearch(String query) async {
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });

    try {
      final response = await sl<LocalDataSource>().searchLegalCases(query);

      if (mounted) {
        setState(() {
          _searchResults = response;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'حدث خطأ أثناء البحث: $e',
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
    return rebuildWithAppTheme((context) {
      final route = ModalRoute.of(context);
      return PopScope(
        canPop: route != null && !route.isFirst,
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.appBar,
            foregroundColor: AppColors.textPrimary,
            surfaceTintColor: Colors.transparent,
            leading: BackButton(
              key: const ValueKey('global-search-back'),
              onPressed: _handleBack,
            ),
            title: TextField(
              controller: _searchController,
              autofocus: true,
              textAlign: TextAlign.right,
              style: TextStyle(color: AppColors.textPrimary),
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                hintText: 'ابحث باسم القضية...',
                border: InputBorder.none,
                hintStyle: TextStyle(color: AppColors.textMuted),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: AppColors.textMuted),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : Icon(Icons.search, color: AppColors.primary),
              ),
              onChanged: _onSearchChanged,
            ),
            elevation: 0,
            actions: const [ThemeToggleButton()],
          ),
          body: StarryBackground(child: _buildBody()),
        ),
      );
    });
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (!_hasSearched || _searchController.text.trim().isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_rounded, size: 72, color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'اكتب اسم أي قضية للبحث عنها في كل الأقسام',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.folder_off_outlined,
              size: 64,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              'لم يتم العثور على أي نتائج مطابقة',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final item = _searchResults[index];
        final isLight = AppThemeController.isLight.value;

        final legalCaseEntity = LegalCaseEntity(
          id: item.id,
          subcategoryId: item.subcategoryId,
          name: item.title,
          description: item.description,
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 14.0),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isLight ? 0.08 : 0.25),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              leading: Icon(
                Icons.arrow_back_ios_new,
                size: 16,
                color: AppColors.textMuted,
              ),
              trailing: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.raisedSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  Icons.article_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              title: Text(
                legalCaseEntity.name,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (legalCaseEntity.description != null &&
                      legalCaseEntity.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      legalCaseEntity.description!,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isLight
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : const Color(0xFF082F49),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      item.subcategoryName,
                      style: TextStyle(
                        fontSize: 11,
                        color: isLight
                            ? AppColors.primary
                            : const Color(0xFF7DD3FC),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              onTap: () => _openCaseFromSearch(item, legalCaseEntity),
            ),
          ),
        );
      },
    );
  }
}
