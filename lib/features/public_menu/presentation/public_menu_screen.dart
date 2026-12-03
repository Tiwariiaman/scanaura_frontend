import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_providers.dart';
import '../../ordering/data/order_repository.dart';
import '../../ordering/presentation/customer_checkout_bottom_sheet.dart';
import '../../ordering/presentation/customer_order_tracking_screen.dart';
import '../../ordering/presentation/order_receipt_screen.dart';
import '../../ordering/data/order_models.dart';
import '../../ordering/presentation/providers/order_cart_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:scanaura_frontend/features/public_menu/presentation/providers/public_notifier.dart';
import 'package:scanaura_frontend/features/public_menu/presentation/providers/public_state.dart';
import 'package:scanaura_frontend/core/utils/whatsapp_helper.dart';

import '../data/customer_selection_controller.dart';
import '../data/models/customer_selection_item.dart';
import '../data/models/menu_category_response.dart';
import '../data/models/menu_item_response.dart';
import '../data/models/menu_response.dart';
import 'theme/public_theme_resolver.dart';

class PublicMenuScreen extends ConsumerStatefulWidget {
  const PublicMenuScreen({
    super.key,
    required this.qrCode,
    this.sharedItemId,
  });

  final String qrCode;
  final String? sharedItemId;

  @override
  ConsumerState<PublicMenuScreen> createState() =>
      _PublicMenuScreenState();
}

class _PublicMenuScreenState extends ConsumerState<PublicMenuScreen> {
  String _searchQuery = '';
  bool _searchActive = false;

  final TextEditingController _searchController =
  TextEditingController();

  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedCategory;

  bool _showVegOnly = false;
  bool _showNonVegOnly = false;
  bool _showBestSellerOnly = false;
  bool _showRecommendedOnly = false;
  String? _selectedOrderService;
  final TextEditingController _orderLocationController = TextEditingController();
  final TextEditingController _orderNoteController = TextEditingController();
  String? _orderLocationLabel;
  String? _orderLocationValue;
  String? _orderNoteValue;

  final CustomerSelectionController _selection =
  CustomerSelectionController();

  @override
  void initState() {
    super.initState();

    Future.microtask(() async {
      final notifier = ref.read(publicNotifierProvider.notifier);

      notifier.setQrCode(widget.qrCode);

      await notifier.loadLanding(widget.qrCode);
      final menu = await notifier.loadMenu();
      if (mounted && widget.sharedItemId?.trim().isNotEmpty == true) {
        _openSharedItemFromLink(menu);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _orderLocationController.dispose();
    _orderNoteController.dispose();
    super.dispose();
  }

  void _openSharedItemFromLink(MenuResponse? menu) {
    final targetId = widget.sharedItemId?.trim();
    if (menu == null || targetId == null || targetId.isEmpty) return;

    for (var categoryIndex = 0; categoryIndex < menu.menu.length; categoryIndex++) {
      final category = menu.menu[categoryIndex];
      for (var itemIndex = 0; itemIndex < category.items.length; itemIndex++) {
        final item = category.items[itemIndex];
        if (item.id == targetId) {
          final entry = _PublicMenuItem(
            item: item,
            categoryName: category.categoryName,
            selectionId: '$categoryIndex:$itemIndex',
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openItemDetails(entry);
          });
          return;
        }
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This item is no longer available. Showing the full menu instead.')),
        );
      }
    });
  }

  Future<void> _shareItem(_PublicMenuItem entry) async {
    final item = entry.item;
    final itemId = item.id?.trim();
    if (itemId == null || itemId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This item link is not available yet. Refresh the menu and try again.')),
      );
      return;
    }

    // API renders Open Graph/Twitter metadata (item name, description and image)
    // before redirecting the visitor to the Flutter public menu.
    final itemUrl = Uri.https(
      'api.scanaura.in',
      '/api/public/share/${widget.qrCode}',
      {'itemId': itemId},
    ).toString();
    final businessName = ref.read(publicNotifierProvider).landing?.businessName.trim();
    final priceText = item.priceAvailable
        ? 'Price: ₹${item.price.toStringAsFixed(2)}'
        : 'Price: Please contact the business';
    final description = item.description?.trim();
    final message = 'Check out ${item.name}'
        '${businessName == null || businessName.isEmpty ? '' : ' at $businessName'}!'
        '${description == null || description.isEmpty ? '' : '\n$description'}\n'
        '$priceText\n$itemUrl\nShared via ScanAura.';

    try {
      await SharePlus.instance.share(
        ShareParams(text: message, title: item.name),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the share menu. Please try again.')),
      );
    }
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  void _openSearch() {
    setState(() {
      _searchActive = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _closeSearch() {
    _searchFocusNode.unfocus();

    setState(() {
      _searchActive = false;
      _searchQuery = '';
      _searchController.clear();
      _clearAllFilters();
    });
  }

  // ===========================================================================
  // DATA
  // ===========================================================================

  List<MenuCategoryResponse> get _categories {
    final menu = ref.read(publicNotifierProvider).menu;
    return menu?.menu ?? const [];
  }

  String get _businessType {
    final landing = ref.read(publicNotifierProvider).landing;

    return landing?.businessType.trim().toUpperCase() ?? 'OTHER';
  }

  bool get _isFoodBusiness => _businessType == 'FOOD';

  _PublicTerminology get _terminology =>
      _terminologyFor(_businessType);

  bool get _whatsappEnabled {
    final landing = ref.read(publicNotifierProvider).landing;
    final number = landing?.whatsapp?.trim();
    return landing?.orderingMode == 'WHATSAPP' &&
        number != null && number.isNotEmpty;
  }

  bool get _fullOrderingMode {
    final landing = ref.read(publicNotifierProvider).landing;
    return landing?.orderingMode == 'FULL_ORDERING' &&
        landing?.fullOrderingEnabled == true &&
        const {'FOOD', 'RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND', 'HOTEL'}.contains(landing?.businessType.toUpperCase());
  }

  bool get _canSelectOrderItems => _whatsappEnabled || _fullOrderingMode;

  String? get _whatsappNumber {
    final landing = ref.read(publicNotifierProvider).landing;

    final number = landing?.whatsapp?.trim();

    if (number == null || number.isEmpty) {
      return null;
    }

    if (landing?.orderingMode != 'WHATSAPP') {
      return null;
    }

    return number;
  }

  // ===========================================================================
  // FILTERED ITEMS
  // ===========================================================================

  List<_PublicMenuItem> get _filteredItems {
    final allItems = <_PublicMenuItem>[];

    for (
    var categoryIndex = 0;
    categoryIndex < _categories.length;
    categoryIndex++
    ) {
      final category = _categories[categoryIndex];

      for (
      var itemIndex = 0;
      itemIndex < category.items.length;
      itemIndex++
      ) {
        final item = category.items[itemIndex];

        allItems.add(
          _PublicMenuItem(
            item: item,
            categoryName: category.categoryName,
            selectionId: '$categoryIndex:$itemIndex',
          ),
        );
      }
    }

    Iterable<_PublicMenuItem> items =
    allItems.where((entry) => entry.item.available);

    if (_selectedCategory != null) {
      items = items.where(
            (entry) => entry.categoryName == _selectedCategory,
      );
    }

    final query = _searchQuery.trim().toLowerCase();

    if (query.isNotEmpty) {
      items = items.where((entry) {
        final item = entry.item;

        return item.name.toLowerCase().contains(query) ||
            (item.description?.toLowerCase().contains(query) ?? false);
      });
    }

    if (_isFoodBusiness && _showVegOnly) {
      items = items.where((entry) => entry.item.veg);
    }

    if (_isFoodBusiness && _showNonVegOnly) {
      items = items.where((entry) => !entry.item.veg);
    }

    if (_showBestSellerOnly) {
      items = items.where((entry) => entry.item.bestSeller);
    }

    if (_showRecommendedOnly) {
      items = items.where((entry) => entry.item.recommended);
    }

    final result = items.toList();

    result.sort((a, b) {
      final bestSellerCompare =
      _boolRank(b.item.bestSeller).compareTo(
        _boolRank(a.item.bestSeller),
      );

      if (bestSellerCompare != 0) {
        return bestSellerCompare;
      }

      final recommendedCompare =
      _boolRank(b.item.recommended).compareTo(
        _boolRank(a.item.recommended),
      );

      if (recommendedCompare != 0) {
        return recommendedCompare;
      }

      return 0;
    });

    return result;
  }

  int _boolRank(bool value) => value ? 1 : 0;

  // ===========================================================================
  // SELECTION
  // ===========================================================================

  bool _isSelected(_PublicMenuItem entry) {
    return _selection.contains(entry.selectionId);
  }

  void _toggleSelection(_PublicMenuItem entry, [Map<String, dynamic>? variant]) {
    if (!_canSelectOrderItems) {
      return;
    }
    setState(() {
      _selection.toggleItem(
        selectionId: entry.selectionId,
        itemName: entry.item.name,
        unitPrice: variant == null ? entry.item.price : _variantEffectivePrice(variant),
        variantId: variant?['id']?.toString(),
        variantName: variant?['name']?.toString(),
      );
    });
  }

  void _increaseSelection(String selectionId) {
    setState(() {
      _selection.increaseQuantity(selectionId);
    });
  }

  void _decreaseSelection(String selectionId) {
    setState(() {
      _selection.decreaseQuantity(selectionId);
    });
  }

  void _removeSelection(String selectionId) {
    setState(() {
      _selection.removeItem(selectionId);
    });
  }

  void _clearSelection() {
    setState(() {
      _selection.clear();
    });
  }

  // ===========================================================================
  // FILTERS
  // ===========================================================================

  void _clearAllFilters() {
    setState(() {
      _selectedCategory = null;
      _showVegOnly = false;
      _showNonVegOnly = false;
      _showBestSellerOnly = false;
      _showRecommendedOnly = false;
    });
  }

  void _toggleCategory(String? category) {
    setState(() {
      _selectedCategory =
      _selectedCategory == category ? null : category;
    });
  }

  void _toggleVeg() {
    if (!_isFoodBusiness) {
      return;
    }

    setState(() {
      _showVegOnly = !_showVegOnly;

      if (_showVegOnly) {
        _showNonVegOnly = false;
      }
    });
  }

  void _toggleNonVeg() {
    if (!_isFoodBusiness) {
      return;
    }

    setState(() {
      _showNonVegOnly = !_showNonVegOnly;

      if (_showNonVegOnly) {
        _showVegOnly = false;
      }
    });
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(publicNotifierProvider);

    final terminology = _terminology;

    if (state.status == PublicStatus.loading &&
        state.menu == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (state.status == PublicStatus.error &&
        state.menu == null) {
      return _buildError(context, state);
    }

    final menu = state.menu;

    if (menu == null) {
      return const Scaffold(
        body: Center(
          child: Text('Content is unavailable.'),
        ),
      );
    }

    final publicTheme = PublicThemeResolver.resolve(
      businessName:
      state.landing?.businessName ?? menu.businessName,
      businessType: state.landing?.businessType ?? '',
      brandColor: state.landing?.brandColor,
    );

    return Theme(
      data: publicTheme.materialTheme(context),
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 18,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                menu.businessName.trim().isEmpty
                    ? terminology.collectionTitle
                    : menu.businessName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: publicTheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                terminology.collectionTitle,
                style: TextStyle(
                  color: publicTheme.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;

            final horizontalPadding = width < 360
                ? 12.0
                : width < 600
                ? 16.0
                : 20.0;

            final maxContentWidth = width >= 1000
                ? 1000.0
                : 720.0;

            return Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () async {
                    await ref
                        .read(publicNotifierProvider.notifier)
                        .refreshMenu();
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: publicTheme.background,
                    ),
                    child: CustomScrollView(
                      physics:
                      const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        const SliverToBoxAdapter(
                          child: SizedBox(height: 12),
                        ),

                        if (_searchActive)
                          SliverToBoxAdapter(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: maxContentWidth,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                  ),
                                  child: _buildSearchAndFilters(
                                    context,
                                    terminology,
                                  ),
                                ),
                              ),
                            ),
                          ),

                        if (_searchActive)
                          const SliverToBoxAdapter(
                            child: SizedBox(height: 20),
                          ),

                        _buildMenuList(
                          context,
                          horizontalPadding,
                          maxContentWidth,
                        ),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 28),
                        ),

                        SliverToBoxAdapter(
                          child: _buildFooter(),
                        ),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 100),
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  right: horizontalPadding,
                  bottom: _selection.isNotEmpty ? 86 : 18,
                  child: Material(
                    color: publicTheme.primary,
                    elevation: 7,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap:
                      _searchActive ? _closeSearch : _openSearch,
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          _searchActive
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          color: publicTheme.onPrimary,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),

                if (_selection.isNotEmpty)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 14,
                    child: _buildSelectionBottomBar(
                      context,
                      publicTheme,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  Widget _buildSearchAndFilters(
      BuildContext context,
      _PublicTerminology terminology,
      ) {
    final theme = Theme.of(context);

    final filtersActive =
        _selectedCategory != null ||
            _showVegOnly ||
            _showNonVegOnly ||
            _showBestSellerOnly ||
            _showRecommendedOnly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: theme.colorScheme.surface,
          elevation: 5,
          borderRadius: BorderRadius.circular(18),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: _searchHint(terminology),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                tooltip: 'Clear',
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  });
                },
                icon: const Icon(Icons.clear_rounded),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        _buildCategoryFilters(_categories),

        const SizedBox(height: 10),

        _buildAttributeFilters(),

        if (filtersActive) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const Icon(
                Icons.clear_rounded,
                size: 18,
              ),
              label: const Text('Clear'),
              onPressed: _clearAllFilters,
            ),
          ),
        ],
      ],
    );
  }

  String _searchHint(_PublicTerminology terminology) {
    final width = MediaQuery.sizeOf(context).width;

    return switch (terminology.collectionTitle) {
      'Menu' => width < 400
          ? 'Search menu...'
          : 'Search menu items...',
      'Services' => 'Search services...',
      _ => width < 400
          ? 'Search catalog...'
          : 'Search catalog items...',
    };
  }

  Widget _buildCategoryFilters(
      List<MenuCategoryResponse> categories,
      ) {
    final categoryNames = categories
        .where(
          (category) =>
      category.categoryName?.trim().isNotEmpty == true,
    )
        .map(
          (category) => category.categoryName!.trim(),
    )
        .toList();

    if (categoryNames.isEmpty) {
      return const SizedBox.shrink();
    }

    return ScrollConfiguration(
      behavior: const _PublicMenuScrollBehavior(),
      child: SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          itemCount: categoryNames.length + 1,
          separatorBuilder: (_, _) =>
          const SizedBox(width: 8),
          itemBuilder: (context, index) {
            if (index == 0) {
              return FilterChip(
                label: const Text('All'),
                selected: _selectedCategory == null,
                onSelected: (_) => _toggleCategory(null),
              );
            }

            final category = categoryNames[index - 1];

            return FilterChip(
              label: Text(category),
              selected: _selectedCategory == category,
              onSelected: (_) => _toggleCategory(category),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAttributeFilters() {
    final chips = <Widget>[];

    if (_isFoodBusiness) {
      chips.add(
        FilterChip(
          avatar: const _VegIndicator(veg: true),
          label: const Text('Veg'),
          selected: _showVegOnly,
          onSelected: (_) => _toggleVeg(),
        ),
      );

      chips.add(
        FilterChip(
          avatar: const _VegIndicator(veg: false),
          label: const Text('Non-Veg'),
          selected: _showNonVegOnly,
          onSelected: (_) => _toggleNonVeg(),
        ),
      );
    }

    chips.add(
      FilterChip(
        avatar: const Icon(
          Icons.star_rounded,
          size: 17,
        ),
        label: const Text('Best Seller'),
        selected: _showBestSellerOnly,
        onSelected: (_) {
          setState(() {
            _showBestSellerOnly = !_showBestSellerOnly;
          });
        },
      ),
    );

    chips.add(
      FilterChip(
        avatar: const Icon(
          Icons.thumb_up_alt_outlined,
          size: 16,
        ),
        label: const Text('Recommended'),
        selected: _showRecommendedOnly,
        onSelected: (_) {
          setState(() {
            _showRecommendedOnly = !_showRecommendedOnly;
          });
        },
      ),
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips,
    );
  }

  // ===========================================================================
  // MENU
  // ===========================================================================

  Widget _buildMenuList(
      BuildContext context,
      double horizontalPadding,
      double maxContentWidth,
      ) {
    final items = _filteredItems;

    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxContentWidth,
            ),
            child: _buildEmptyState(context),
          ),
        ),
      );
    }

    final browsingNaturally =
        !_searchActive &&
            _selectedCategory == null &&
            _searchQuery.trim().isEmpty &&
            !_showVegOnly &&
            !_showNonVegOnly &&
            !_showBestSellerOnly &&
            !_showRecommendedOnly;

    if (browsingNaturally) {
      return SliverPadding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
        ),
        sliver: SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.stretch,
                children: List.generate(
                  _categories.length,
                      (categoryIndex) {
                    final category = _categories[categoryIndex];

                    final available = category.items
                        .asMap()
                        .entries
                        .where(
                          (entry) => entry.value.available,
                    )
                        .toList();

                    if (available.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    final title =
                    category.categoryName?.trim().isNotEmpty ==
                        true
                        ? category.categoryName!.trim()
                        : 'More ${_terminology.itemTitle}s';

                    return Padding(
                      padding: const EdgeInsets.only(
                        bottom: 28,
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          _buildCategoryHeader(
                            context,
                            title,
                          ),
                          const SizedBox(height: 14),
                          ...available.map(
                                (entry) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: 14,
                              ),
                              child: _buildItemCard(
                                context,
                                _PublicMenuItem(
                                  item: entry.value,
                                  categoryName:
                                  category.categoryName,
                                  selectionId:
                                  '$categoryIndex:${entry.key}',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
      ),
      sliver: SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxContentWidth,
            ),
            child: _buildFilteredResults(
              context,
              items,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredResults(
      BuildContext context,
      List<_PublicMenuItem> items,
      ) {
    final grouped = <String, List<_PublicMenuItem>>{};

    for (final item in items) {
      final category =
      item.categoryName?.trim().isNotEmpty == true
          ? item.categoryName!.trim()
          : 'More ${_terminology.itemTitle}s';

      grouped.putIfAbsent(
        category,
            () => <_PublicMenuItem>[],
      ).add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in grouped.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCategoryHeader(
                  context,
                  group.key,
                ),
                const SizedBox(height: 14),
                ...group.value.map(
                      (item) => Padding(
                    padding: const EdgeInsets.only(
                      bottom: 14,
                    ),
                    child: _buildItemCard(
                      context,
                      item,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCategoryHeader(
      BuildContext context,
      String title,
      ) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(
        left: 2,
        right: 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -.45,
              ),
            ),
          ),
          Container(
            width: 30,
            height: 2,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(
                alpha: .30,
              ),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ),
    );
  }


  // ===========================================================================
  // ITEM CARD
  // ===========================================================================

  Widget _buildItemCard(
      BuildContext context,
      _PublicMenuItem entry,
      ) {
    final item = entry.item;
    final imageUrl = item.imageUrl?.trim();
    final hasImage =
        imageUrl != null && imageUrl.isNotEmpty;
    final selected = _isSelected(entry);
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openItemDetails(entry),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: 108,
          ),
          padding: const EdgeInsets.fromLTRB(
            10,
            10,
            9,
            10,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(
              alpha: .92,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary.withValues(
                alpha: .30,
              )
                  : const Color(0xFFE8ECEB),
              width: selected ? 1.25 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF172025).withValues(
                  alpha: .035,
                ),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // IMAGE
              if (hasImage) ...[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openImageViewer(
                    context,
                    item,
                  ),
                  child: _buildItemImage(
                    context,
                    item,
                    76,
                  ),
                ),
                const SizedBox(width: 12),
              ],

              // CONTENT
              Expanded(
                child: _buildItemContent(
                  context,
                  entry,
                ),
              ),

              const SizedBox(width: 7),

              // SMALL PLUS / QUANTITY
              _buildSmallAddButton(
                context,
                entry,
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildSmallAddButton(
      BuildContext context,
      _PublicMenuItem entry,
      ) {
    final theme = Theme.of(context);
    final selectedItem = _selection.item(
      entry.selectionId,
    );

    if (selectedItem == null) {
      return Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: Ink(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: theme.colorScheme.primary.withValues(
                alpha: _canSelectOrderItems ? .30 : .12,
              ),
            ),
            color: theme.colorScheme.primary.withValues(
              alpha: _canSelectOrderItems ? .055 : .025,
            ),
          ),
          child: InkWell(
            onTap: _canSelectOrderItems
                ? () => _toggleSelection(entry)
                : null,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 31,
              height: 31,
              child: Icon(
                Icons.add_rounded,
                size: 19,
                color: _canSelectOrderItems
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant
                    .withValues(alpha: .38),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 31,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(
          alpha: .065,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(
            alpha: .16,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () {
              _decreaseSelection(entry.selectionId);
            },
            child: SizedBox(
              width: 27,
              height: 31,
              child: Icon(
                Icons.remove_rounded,
                size: 14,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Text(
            '${selectedItem.quantity}',
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          InkWell(
            onTap: () {
              _increaseSelection(entry.selectionId);
            },
            child: SizedBox(
              width: 27,
              height: 31,
              child: Icon(
                Icons.add_rounded,
                size: 14,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildItemContent(
      BuildContext context,
      _PublicMenuItem entry,
      ) {
    final item = entry.item;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.colorScheme.onSurface,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  letterSpacing: -.25,
                ),
              ),
            ),
            if (_isFoodBusiness) ...[
              const SizedBox(width: 5),
              _VegIndicator(
                veg: item.veg,
              ),
            ],
          ],
        ),

        if (item.description?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 4),
          Text(
            item.description!.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.28,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],

        const SizedBox(height: 7),

        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              item.priceAvailable ? '₹${item.price.toStringAsFixed(0)}' : 'Price on request',
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: -.3,
              ),
            ),
            if (item.hasDiscount) ...[
              const SizedBox(width: 7),
              Text(
                '₹${item.originalPrice!.toStringAsFixed(0)}',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F6EE),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${(item.discountPercentage ?? ((item.originalPrice! - item.price) / item.originalPrice! * 100)).round()}% OFF',
                  style: const TextStyle(color: Color(0xFF167443), fontSize: 9.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
            const SizedBox(width: 7),
            if (item.variants.isNotEmpty)
              const _CompactBadge(label: 'Options', icon: Icons.tune_rounded),
            if (item.bestSeller)
              _CompactBadge(
                label: 'Best Seller',
                icon: Icons.star_rounded,
                color: theme.colorScheme.primary,
              ),
            if (item.recommended && !item.bestSeller)
              _CompactBadge(
                label: 'Recommended',
                icon: Icons.thumb_up_alt_outlined,
                color: theme.colorScheme.primary,
              ),
          ],
        ),
      ],
    );
  }


  // ===========================================================================
  // ITEM DETAILS POPUP
  // ===========================================================================

  void _openItemDetails(_PublicMenuItem entry) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetContext) {
        return _ItemDetailsSheet(
          entry: entry,
          isFoodBusiness: _isFoodBusiness,
          orderingEnabled: _canSelectOrderItems,
          isSelected: _isSelected(entry),
          onImageTap: () {
            Navigator.of(sheetContext).pop();
            Future.microtask(() {
              if (mounted) {
                _openImageViewer(
                  context,
                  entry.item,
                );
              }
            });
          },
          onAdd: (variant) {
            if (!_canSelectOrderItems) {
              return;
            }

            _toggleSelection(entry, variant);
            Navigator.of(sheetContext).pop();
          },
          onShare: () => _shareItem(entry),
        );
      },
    );
  }

  // ===========================================================================
  // IMAGE VIEWER
  // ===========================================================================

  void _openImageViewer(
      BuildContext context,
      MenuItemResponse item,
      ) {
    final imageUrl = item.imageUrl?.trim();

    if (imageUrl == null || imageUrl.isEmpty) {
      return;
    }

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .92),
      builder: (dialogContext) {
        return Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  panEnabled: true,
                  child: Center(
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) {
                        return const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white,
                          size: 56,
                        );
                      },
                    ),
                  ),
                ),
              ),

              Positioned(
                top: 18,
                right: 18,
                child: SafeArea(
                  child: Material(
                    color: Colors.white.withValues(
                      alpha: .18,
                    ),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                      },
                      child: const SizedBox(
                        width: 46,
                        height: 46,
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 25,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // IMAGE
  // ===========================================================================

  Widget _buildItemImage(
      BuildContext context,
      MenuItemResponse item,
      double size,
      ) {
    final imageUrl = item.imageUrl?.trim();

    if (imageUrl == null || imageUrl.isEmpty) {
      return const SizedBox.shrink();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) {
          return Container(
            width: size,
            height: size,
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(
              Icons.broken_image_outlined,
              size: 22,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant,
            ),
          );
        },
        loadingBuilder: (context, child, progress) {
          if (progress == null) {
            return child;
          }

          return Container(
            width: size,
            height: size,
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // SELECTION BOTTOM BAR
  // ===========================================================================

  Widget _buildSelectionBottomBar(
      BuildContext context,
      dynamic publicTheme,
      ) {
    final theme = Theme.of(context);
    final itemCount = _selection.totalUnitCount;
    final total = _selection.estimatedTotal;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: _openSelectionSheet,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            11,
            9,
            9,
            9,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(
              alpha: .96,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: theme.colorScheme.primary.withValues(
                alpha: .14,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF172025).withValues(
                  alpha: .10,
                ),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(
                        alpha: .075,
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.shopping_bag_outlined,
                      color: theme.colorScheme.primary,
                      size: 21,
                    ),
                  ),
                  Positioned(
                    top: -5,
                    right: -5,
                    child: Container(
                      width: 21,
                      height: 21,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        '$itemCount',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$itemCount ${itemCount == 1 ? 'item' : 'items'} selected',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selection.hasUnknownPrice ? 'Total: NA' : '₹${total.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View',
                      style: TextStyle(
                        color: theme.colorScheme.onPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.onPrimary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // BOTTOM SHEET
  // ===========================================================================

  void _openSelectionSheet() {
    if (_selection.isEmpty) {
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);

            return Container(
              constraints: BoxConstraints(
                maxHeight:
                MediaQuery.sizeOf(context).height * .78,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(
                    alpha: .16,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(
                      alpha: .16,
                    ),
                    blurRadius: 28,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),

                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant
                          .withValues(alpha: .35),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      18,
                      12,
                      10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: .10,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.shopping_bag_outlined,
                                  color: theme.colorScheme.primary,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  'Your Selection',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear',
                          onPressed: () {
                            _clearSelection();
                            Navigator.of(sheetContext).pop();
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(
                        20,
                        4,
                        20,
                        16,
                      ),
                      itemCount:
                      _selection.selectedItems.length,
                      separatorBuilder: (_, _) =>
                      const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final selected =
                        _selection.selectedItems[index];

                        return _buildSelectedItemRow(
                          context,
                          selected,
                          onIncrease: () {
                            _increaseSelection(
                              selected.selectionId,
                            );
                            setSheetState(() {});
                          },
                          onDecrease: () {
                            _decreaseSelection(
                              selected.selectionId,
                            );
                            setSheetState(() {});

                            if (_selection.isEmpty &&
                                Navigator.of(sheetContext)
                                    .canPop()) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                          onRemove: () {
                            _removeSelection(
                              selected.selectionId,
                            );
                            setSheetState(() {});

                            if (_selection.isEmpty &&
                                Navigator.of(sheetContext)
                                    .canPop()) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                        );
                      },
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      14,
                      20,
                      18,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      border: Border(
                        top: BorderSide(
                          color: theme.colorScheme.outline
                              .withValues(alpha: .18),
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Estimated Total',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              _selection.hasUnknownPrice ? 'NA' : '₹${_selection.estimatedTotal.toStringAsFixed(2)}',
                              style: theme
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                fontWeight: FontWeight.w900,
                                color:
                                theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                            },
                            child: Text(
                              'Continue Browsing',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),

                        if (_canSelectOrderItems) ...[
                          const SizedBox(height: 9),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: theme.colorScheme.primary,
                                foregroundColor: theme.colorScheme.onPrimary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                if (_fullOrderingMode) {
                                  _continueToScanAuraCheckout();
                                } else {
                                  _sendSelectionToWhatsApp();
                                }
                              },
                              icon: Icon(
                                _fullOrderingMode ? Icons.shopping_cart_checkout : Icons.chat_rounded,
                              ),
                              label: Text(
                                _fullOrderingMode ? 'Continue to checkout' : _whatsappButtonText,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSelectedItemRow(
      BuildContext context,
      CustomerSelectionItem item, {
        required VoidCallback onIncrease,
        required VoidCallback onDecrease,
        required VoidCallback onRemove,
      }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(
            alpha: .12,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .025),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  item.itemName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.hasPrice ? '₹${item.unitPrice.toStringAsFixed(2)} each' : 'Price: NA',
                  style: TextStyle(
                    color: theme
                        .colorScheme
                        .onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Container(
            height: 38,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: theme.colorScheme.outline
                    .withValues(alpha: .20),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Decrease',
                  onPressed: onDecrease,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 38,
                  ),
                  icon: const Icon(
                    Icons.remove_rounded,
                    size: 17,
                  ),
                ),
                Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                IconButton(
                  tooltip: 'Increase',
                  onPressed: onIncrease,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 38,
                  ),
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 17,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 4),

          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _continueToScanAuraCheckout() async {
    if (!_fullOrderingMode || _selection.isEmpty) return;

    final selectedItems = _selection.selectedItems;
    final cart = ref.read(orderCartProvider.notifier);
    cart.clear();

    for (final selected in selectedItems) {
      final parts = selected.selectionId.split(':');
      if (parts.length != 2) {
        _showOrderModeMessage('One selected item could not be identified. Please refresh the menu.');
        cart.clear();
        return;
      }
      final categoryIndex = int.tryParse(parts[0]);
      final itemIndex = int.tryParse(parts[1]);
      if (categoryIndex == null || itemIndex == null ||
          categoryIndex < 0 || categoryIndex >= _categories.length ||
          itemIndex < 0 || itemIndex >= _categories[categoryIndex].items.length) {
        _showOrderModeMessage('A selected item is no longer available. Please refresh the menu.');
        cart.clear();
        return;
      }
      final item = _categories[categoryIndex].items[itemIndex];
      final catalogId = item.id?.trim();
      if (catalogId == null || catalogId.isEmpty || (selected.variantId == null && (!item.priceAvailable || item.price <= 0)) || selected.unitPrice <= 0) {
        _showOrderModeMessage('Every selected item must have a valid price and catalogue ID for online ordering.');
        cart.clear();
        return;
      }
      cart.addCatalog(id: catalogId, name: item.name, price: selected.unitPrice, variantId: selected.variantId, variantName: selected.variantName);
      final cartLineId = selected.variantId == null ? catalogId : '$catalogId:${selected.variantId}';
      for (var quantity = 1; quantity < selected.quantity; quantity++) {
        cart.increment(cartLineId);
      }
    }

    final landing = ref.read(publicNotifierProvider).landing;
    if (landing == null || !mounted) {
      cart.clear();
      _showOrderModeMessage('Business information is still loading. Please try again.');
      return;
    }
    final repository = OrderRepository(ref.read(apiClientProvider));
    final orderLines = List<OrderCartLine>.from(ref.read(orderCartProvider));
    final placedOrder = await showModalBottomSheet<PlacedOrder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CustomerCheckoutBottomSheet(
        qrCode: widget.qrCode,
        repository: repository,
        lines: orderLines,
        landing: landing,
      ),
    );
    if (!mounted || placedOrder == null) return;
    cart.clear();
    _selection.clear();
    if (mounted) setState(() {});
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderReceiptScreen(
        order: placedOrder.raw,
        ownerView: false,
        onTrack: () {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CustomerOrderTrackingScreen(
              repository: repository,
              qrCode: widget.qrCode,
              initialOrderNumber: placedOrder.orderNumber,
              initialPhone: placedOrder.raw['customerPhone']?.toString(),
            ),
          ));
        },
      ),
    ));
  }

  void _showOrderModeMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ===========================================================================
  // WHATSAPP
  // ===========================================================================

  String get _whatsappButtonText {
    switch (_businessType) {
      case 'FOOD':
        return 'Send Order on WhatsApp';

      case 'HOTEL':
        return 'Send Enquiry on WhatsApp';

      case 'SERVICES':
        return 'Send Enquiry on WhatsApp';

      case 'RETAIL':
      case 'ECOMMERCE':
      case 'PERSONAL_BRAND':
        return 'Send on WhatsApp';

      default:
        return 'Send on WhatsApp';
    }
  }

  String _buildWhatsAppMessage() {
    final businessType = _businessType;

    final buffer = StringBuffer();

    if (businessType == 'FOOD') {
      buffer.writeln('Hi, I would like to order:');
    } else if (businessType == 'HOTEL') {
      buffer.writeln('Hi, I would like to enquire about:');
    } else if (businessType == 'SERVICES') {
      buffer.writeln('Hi, I would like to enquire about:');
    } else if (businessType == 'RETAIL' ||
        businessType == 'ECOMMERCE' ||
        businessType == 'PERSONAL_BRAND') {
      buffer.writeln('Hi, I am interested in:');
    } else {
      buffer.writeln('Hi, I would like to know more about:');
    }

    if (_selectedOrderService != null) {
      buffer.writeln('Service: $_selectedOrderService');
    }
    buffer.writeln();

    for (final item in _selection.selectedItems) {
      buffer.writeln(
        '${item.quantity} × ${item.itemName}${item.variantName == null ? '' : ' (${item.variantName})'} - '
            '${item.hasPrice ? '₹${item.estimatedTotal.toStringAsFixed(2)}' : 'Price: NA'}',
      );
    }

    buffer.writeln();
    buffer.writeln(
      'Estimated Total: '
          '${_selection.hasUnknownPrice ? 'NA (some item prices are not set)' : '₹${_selection.estimatedTotal.toStringAsFixed(2)}'}',
    );

    if (_orderLocationValue?.trim().isNotEmpty == true && _orderLocationLabel != null) {
      buffer.writeln();
      buffer.writeln('$_orderLocationLabel: ${_orderLocationValue!.trim()}');
    }
    if (_orderNoteValue?.trim().isNotEmpty == true) {
      buffer.writeln();
      buffer.writeln('Note: ${_orderNoteValue!.trim()}');
    }

    buffer.writeln();
    buffer.write('Sent via ScanAura');

    return buffer.toString();
  }

  bool get _selectionIsRoomsCategory {
    if (_businessType != 'HOTEL' || _selection.isEmpty) return false;
    for (final selected in _selection.selectedItems) {
      final parts = selected.selectionId.split(':');
      if (parts.isEmpty) return false;
      final index = int.tryParse(parts.first);
      if (index == null || index < 0 || index >= _categories.length) return false;
      if (!(_categories[index].categoryName ?? '').trim().toLowerCase().contains('room')) return false;
    }
    return true;
  }

  Future<String?> _chooseOrderService() async {
    final landing = ref.read(publicNotifierProvider).landing;
    if (landing == null) return null;
    if (_selectionIsRoomsCategory) return null; // Rooms always go straight to WhatsApp.
    if (!['FOOD', 'HOTEL', 'RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND'].contains(_businessType)) return ''; 

    final options = <(String, String, IconData)>[];
    if (_businessType == 'FOOD') {
      if (landing.dineInEnabled) options.add(('Dine-in', 'Enjoy your order at your table', Icons.table_restaurant_rounded));
      if (landing.takeawayEnabled) options.add(('Takeaway', 'Pick up when it is ready', Icons.shopping_bag_outlined));
      if (landing.deliveryEnabled) options.add(('Delivery', 'Get it delivered to you', Icons.delivery_dining_rounded));
    } else if (_businessType == 'HOTEL') {
      if (landing.roomServiceEnabled) options.add(('Room service', 'Delivered to your room', Icons.bed_outlined));
      if (landing.selfServiceEnabled) options.add(('Self-service', 'Collect or order at the counter', Icons.room_service_outlined));
    } else if (['RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND'].contains(_businessType)) {
      if (landing.deliveryEnabled) options.add(('Delivery', 'Have your order delivered', Icons.local_shipping_outlined));
      if (landing.pickupEnabled) options.add(('Pickup', 'Collect your order in person', Icons.storefront_outlined));
    }
    if (options.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Online ordering is not available right now. Please contact the business directly.')));
      return null;
    }
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetContext) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: BoxDecoration(
              color: Theme.of(sheetContext).colorScheme.surface.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(8)))),
              const SizedBox(height: 18),
              Text('How would you like your order?', style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('Choose an option to continue to WhatsApp.', style: Theme.of(sheetContext).textTheme.bodyMedium),
              const SizedBox(height: 18),
              for (final option in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Theme.of(sheetContext).colorScheme.surfaceContainerHighest.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(sheetContext).pop(option.$1),
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Row(children: [
                          Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFF25D366).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(15)), child: Icon(option.$3, color: const Color(0xFF128C7E))),
                          const SizedBox(width: 13),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(option.$1, style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(option.$2, style: Theme.of(sheetContext).textTheme.bodySmall)])),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<bool> _collectOptionalOrderDetails(String? service) async {
    final normalizedService = service?.toLowerCase();
    final isDineIn = normalizedService == 'dine-in';
    final isRoomService = normalizedService == 'room service';
    final isDelivery = normalizedService == 'delivery';
    final isPickup = normalizedService == 'pickup';
    if (!isDineIn && !isRoomService && !isDelivery && !isPickup) {
      _orderLocationValue = null;
      _orderLocationLabel = null;
      _orderNoteValue = null;
      return true;
    }

    _orderLocationController.clear();
    _orderNoteController.clear();
    final label = isDineIn ? 'Table number (optional)' : isRoomService ? 'Room number (optional)' : isDelivery ? 'Delivery address' : 'Pickup note (optional)';
    final hint = isDineIn ? 'e.g. Table 4' : isRoomService ? 'e.g. Room 203' : isDelivery ? 'House number, street, area and city' : 'Preferred collection time (optional)';
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
              decoration: BoxDecoration(
                color: Theme.of(sheetContext).colorScheme.surface.withValues(alpha: 0.94),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
              ),
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(8)))),
                  const SizedBox(height: 20),
                  Row(children: [
                    Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFF25D366).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.chat_rounded, color: Color(0xFF128C7E))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(isDineIn ? 'Dine-in details' : isRoomService ? 'Room service details' : isDelivery ? 'Delivery details' : 'Pickup details', style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text('Optional — add details to help the team serve you.', style: Theme.of(sheetContext).textTheme.bodySmall),
                    ])),
                  ]),
                  const SizedBox(height: 22),
                  Text(label, style: Theme.of(sheetContext).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextField(controller: _orderLocationController, textCapitalization: TextCapitalization.words, minLines: isDelivery ? 2 : 1, maxLines: isDelivery ? 3 : 1, decoration: InputDecoration(hintText: hint, prefixIcon: Icon(isDineIn ? Icons.table_restaurant_rounded : isRoomService ? Icons.meeting_room_outlined : isDelivery ? Icons.location_on_outlined : Icons.storefront_outlined), filled: true, fillColor: Theme.of(sheetContext).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
                  const SizedBox(height: 16),
                  Text('Message for the business (optional)', style: Theme.of(sheetContext).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TextField(controller: _orderNoteController, minLines: 2, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: 'e.g. Less spicy, extra napkins…', prefixIcon: const Icon(Icons.edit_note_rounded), alignLabelWithHint: true, filled: true, fillColor: Theme.of(sheetContext).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
                  const SizedBox(height: 20),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Continue to WhatsApp'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C7E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  )),
                  const SizedBox(height: 8),
                  Center(child: TextButton(onPressed: () => Navigator.of(sheetContext).pop(false), child: const Text('Go back'))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    if (result != true) return false;
    if (isDelivery && _orderLocationController.text.trim().isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a delivery address to continue.')));
      return false;
    }
    _orderLocationLabel = isDineIn ? 'Table number' : isRoomService ? 'Room number' : isDelivery ? 'Delivery address' : 'Pickup note';
    _orderLocationValue = _orderLocationController.text.trim();
    _orderNoteValue = _orderNoteController.text.trim();
    return true;
  }

  Future<void> _sendSelectionToWhatsApp() async {
    final whatsapp = _whatsappNumber;

    if (whatsapp == null || _selection.isEmpty) {
      return;
    }

    final phone = normalizeWhatsAppRecipient(whatsapp);

    if (phone.isEmpty) {
      return;
    }

    final service = await _chooseOrderService();
    if (service == null) {
      // null also means the hotel Rooms category exception (direct WhatsApp).
      if (!_selectionIsRoomsCategory && ['FOOD', 'HOTEL', 'RETAIL', 'ECOMMERCE', 'PERSONAL_BRAND'].contains(_businessType)) return;
    }
    _selectedOrderService = (service?.isNotEmpty == true) ? service : null;
    final detailsAccepted = await _collectOptionalOrderDetails(_selectedOrderService);
    if (!detailsAccepted) return;
    final message = _buildWhatsAppMessage();

    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to open WhatsApp.',
            ),
          ),
        );
        return;
      }

      if (launched && mounted) {
        _clearSelection();
        setState(() {
          _selectedOrderService = null;
          _orderLocationValue = null;
          _orderLocationLabel = null;
          _orderNoteValue = null;
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to open WhatsApp.',
          ),
        ),
      );
    }
  }

  // ===========================================================================
  // EMPTY STATE
  // ===========================================================================

  Widget _buildEmptyState(BuildContext context) {
    final terminology = _terminology;

    final hasFilters =
        _searchQuery.trim().isNotEmpty ||
            _selectedCategory != null ||
            (_isFoodBusiness &&
                (_showVegOnly || _showNonVegOnly)) ||
            _showBestSellerOnly ||
            _showRecommendedOnly;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 42,
      ),
      child: Column(
        children: [
          Icon(
            terminology.collectionTitle == 'Menu'
                ? Icons.restaurant_menu_outlined
                : terminology.collectionTitle == 'Services'
                ? Icons.design_services_outlined
                : Icons.inventory_2_outlined,
            size: 50,
            color: Theme.of(context)
                .colorScheme
                .onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          Text(
            'No ${terminology.itemTitle.toLowerCase()}s found',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            hasFilters
                ? 'Try changing your search or filters.'
                : 'This business has not added any available ${terminology.itemTitle.toLowerCase()}s yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (hasFilters) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _clearAllFilters,
              child: const Text('Clear Filters'),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // FOOTER
  // ===========================================================================

  Widget _buildFooter() {
    return Column(
      children: [
        Builder(
          builder: (context) {
            final theme = Theme.of(context);

            return Column(
              children: [
                Text(
                  'Powered by ScanAura',
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  'Own a business? Grow it with ScanAura.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                TextButton(
                  onPressed: () {
                    context.go('/register');
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.primary,
                  ),
                  child: Text(
                    'Create your business account →',
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

                const SizedBox(height: 4),

                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {
                        context.push('/terms-and-conditions');
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Terms & Conditions',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),

                    Text(
                      '•',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),

                    TextButton(
                      onPressed: () {
                        context.push('/privacy-policy');
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Privacy Policy',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),

                    Text(
                      '•',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),

                    TextButton(
                      onPressed: () {
                        context.push('/contact-us');
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Contact Us',
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ===========================================================================
  // ERROR
  // ===========================================================================

  Widget _buildError(
      BuildContext context,
      PublicState state,
      ) {
    if (state.isBusinessUnavailable) {
      return _buildMaintenancePage(context);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 52,
                    color: Theme.of(context)
                        .colorScheme
                        .error,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to load content',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.errorMessage ??
                        'Unable to load content.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        ref
                            .read(
                          publicNotifierProvider.notifier,
                        )
                            .loadMenu();
                      },
                      icon: const Icon(
                        Icons.refresh_rounded,
                      ),
                      label: const Text('Retry'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMaintenancePage(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 460,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: theme.colorScheme
                          .surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.engineering_outlined,
                      size: 44,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'This page is temporarily unavailable',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'This business\'s ScanAura page is currently under maintenance. Please check back later.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.5,
                      color:
                      theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Powered by ScanAura',
                    style: TextStyle(
                      color:
                      theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ITEM DETAILS SHEET
// =============================================================================

// =============================================================================
// ITEM DETAILS SHEET
// =============================================================================

double? _readMenuPrice(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

double _variantEffectivePrice(Map<String, dynamic> variant) {
  // Accept both Jackson camelCase and snake_case payloads. `price` is the
  // legacy effective price; explicit offerPrice takes precedence.
  return _readMenuPrice(variant['offerPrice']) ??
      _readMenuPrice(variant['offer_price']) ??
      _readMenuPrice(variant['price']) ??
      _readMenuPrice(variant['originalPrice']) ??
      _readMenuPrice(variant['original_price']) ??
      0;
}

double? _variantOriginalPrice(Map<String, dynamic> variant) {
  return _readMenuPrice(variant['originalPrice']) ??
      _readMenuPrice(variant['original_price']) ??
      _readMenuPrice(variant['regularPrice']) ??
      _readMenuPrice(variant['mrp']) ??
      _readMenuPrice(variant['price']);
}

List<Map<String, dynamic>> _sortedActiveVariants(List<Map<String, dynamic>> variants) {
  final result = variants.where((v) => v['active'] != false).toList();
  const order = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'XXXL'];
  result.sort((a, b) {
    final an = (a['name'] ?? '').toString().trim().toUpperCase();
    final bn = (b['name'] ?? '').toString().trim().toUpperCase();
    final ai = order.indexOf(an), bi = order.indexOf(bn);
    if (ai >= 0 || bi >= 0) {
      if (ai < 0) return 1;
      if (bi < 0) return -1;
      return ai.compareTo(bi);
    }
    final av = double.tryParse(an), bv = double.tryParse(bn);
    if (av != null && bv != null) return av.compareTo(bv);
    final ao = (a['displayOrder'] as num?)?.toInt() ?? 0;
    final bo = (b['displayOrder'] as num?)?.toInt() ?? 0;
    final byOrder = ao.compareTo(bo);
    return byOrder != 0 ? byOrder : _variantEffectivePrice(a).compareTo(_variantEffectivePrice(b));
  });
  return result;
}

class _ItemDetailsSheet extends StatefulWidget {
  const _ItemDetailsSheet({
    required this.entry,
    required this.isFoodBusiness,
    required this.orderingEnabled,
    required this.isSelected,
    required this.onImageTap,
    required this.onAdd,
    required this.onShare,
  });

  final _PublicMenuItem entry;
  final bool isFoodBusiness;
  final bool orderingEnabled;
  final bool isSelected;
  final VoidCallback onImageTap;
  final ValueChanged<Map<String, dynamic>?> onAdd;
  final VoidCallback onShare;

  @override
  State<_ItemDetailsSheet> createState() => _ItemDetailsSheetState();
}

class _ItemDetailsSheetState extends State<_ItemDetailsSheet> {
  Map<String, dynamic>? _selectedVariant;

  @override
  void initState() {
    super.initState();
    final options = _sortedActiveVariants(widget.entry.item.variants);
    if (options.isNotEmpty) _selectedVariant = options.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.entry.item;
    final options = _sortedActiveVariants(item.variants);
    final selected = _selectedVariant;
    final selectedPrice = selected == null
        ? item.price
        : _variantEffectivePrice(selected);

    // The effective price is the amount the customer will pay.
    // Prefer offerPrice, then originalPrice, then legacy price for older data.
    final selectedOriginal = selected == null
        ? item.originalPrice
        : _variantOriginalPrice(selected);

    final hasSelectedDiscount =
        selectedOriginal != null && selectedOriginal > selectedPrice;
    final selectedDiscount = hasSelectedDiscount
        ? ((selectedOriginal! - selectedPrice) / selectedOriginal * 100).round()
        : 0;

    final imageUrl = item.imageUrl?.trim();
    final hasImage =
        imageUrl != null && imageUrl.isNotEmpty;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .88,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(30),
        ),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(
            alpha: .14,
          ),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // =================================================================
            // HEADER
            // =================================================================
            if (hasImage)
              Stack(
                children: [
                  GestureDetector(
                    onTap: widget.onImageTap,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                      child: Image.network(
                        imageUrl,
                        width: double.infinity,
                        height: 240,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) {
                          return Container(
                            width: double.infinity,
                            height: 240,
                            color: theme
                                .colorScheme
                                .surfaceContainerHighest,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 42,
                              color: theme
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          );
                        },
                        loadingBuilder:
                            (context, child, progress) {
                          if (progress == null) {
                            return child;
                          }

                          return Container(
                            width: double.infinity,
                            height: 240,
                            color: theme
                                .colorScheme
                                .surfaceContainerHighest,
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Close button
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Material(
                      color: Colors.black.withValues(
                        alpha: .48,
                      ),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          Navigator.of(context).pop();
                        },
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Zoom hint
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(
                          alpha: .52,
                        ),
                        borderRadius:
                        BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Tap image to zoom',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else
            // ===============================================================
            // NO IMAGE HEADER
            // ===============================================================
              SizedBox(
                height: 64,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 14,
                      right: 14,
                    ),
                    child: Material(
                      color: theme.colorScheme
                          .surfaceContainerHighest,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          Navigator.of(context).pop();
                        },
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.close_rounded,
                            color: theme
                                .colorScheme
                                .onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // =================================================================
            // CONTENT
            // =================================================================
            Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                hasImage ? 20 : 4,
                22,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category
                  if (widget.entry.categoryName
                      ?.trim()
                      .isNotEmpty ==
                      true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary
                            .withValues(alpha: .10),
                        borderRadius:
                        BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.entry.categoryName!.trim(),
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),

                  if (widget.entry.categoryName
                      ?.trim()
                      .isNotEmpty ==
                      true)
                    const SizedBox(height: 14),

                  // Item name + veg indicator
                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: theme
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.4,
                          ),
                        ),
                      ),

                      if (widget.isFoodBusiness) ...[
                        const SizedBox(width: 10),
                        _VegIndicator(
                          veg: item.veg,
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Price row: offer price in red, real price struck through,
                  // and discount badge in green (matching the requested design).
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      Text(
                        (options.isNotEmpty || item.priceAvailable)
                            ? '₹${selectedPrice.toStringAsFixed(0)}'
                            : 'Price on request',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: const Color(0xFFE53935),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (hasSelectedDiscount) ...[
                        Text(
                          '₹${selectedOriginal!.toStringAsFixed(0)}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: const Color(0xFF263238),
                            decoration: TextDecoration.lineThrough,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5EE),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            '$selectedDiscount% OFF',
                            style: const TextStyle(
                              color: Color(0xFF087443),
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Variety selector. Each option shows its offer and real price.
                  if (options.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Choose size / variety',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: options.map((option) {
                        final active = identical(option, _selectedVariant) ||
                            option['id']?.toString() ==
                                _selectedVariant?['id']?.toString();

                        final offerPrice = _variantEffectivePrice(option);
                        final originalPrice = _variantOriginalPrice(option);
                        final hasDiscount = originalPrice != null &&
                            originalPrice > offerPrice;
                        final discount = hasDiscount
                            ? ((originalPrice! - offerPrice) /
                                    originalPrice *
                                    100)
                                .round()
                            : 0;

                        return ChoiceChip(
                          selected: active,
                          onSelected: (_) {
                            setState(() => _selectedVariant = option);
                          },
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${option['name'] ?? 'Option'} · ₹${offerPrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (hasDiscount)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹${originalPrice!.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: active
                                            ? theme.colorScheme.onSecondaryContainer
                                            : theme.colorScheme.onSurfaceVariant,
                                        decoration:
                                            TextDecoration.lineThrough,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '$discount% OFF',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF167443),
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  // Description
                  if (item.description
                      ?.trim()
                      .isNotEmpty ==
                      true) ...[
                    const SizedBox(height: 14),
                    Text(
                      item.description!.trim(),
                      style: theme
                          .textTheme
                          .bodyLarge
                          ?.copyWith(
                        height: 1.5,
                        color: theme
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                    ),
                  ],

                  // Badges
                  if (item.bestSeller ||
                      item.recommended) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (item.bestSeller)
                          const _CompactBadge(
                            label: 'Best Seller',
                            icon: Icons.star_rounded,
                          ),
                        if (item.recommended)
                          const _CompactBadge(
                            label: 'Recommended',
                            icon: Icons
                                .thumb_up_alt_outlined,
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Add button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                        theme.colorScheme.primary,
                        foregroundColor:
                        theme.colorScheme.onPrimary,
                        disabledBackgroundColor:
                        theme.colorScheme.primary
                            .withValues(alpha: .10),
                        disabledForegroundColor:
                        theme
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: .55),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(14),
                        ),
                      ),
                      onPressed:
                      widget.orderingEnabled ? () => widget.onAdd(_selectedVariant) : null,
                      icon: const Icon(
                        Icons.add_rounded,
                        size: 19,
                      ),
                      label: Text(
                        widget.isSelected
                            ? 'Add Another'
                            : 'Add',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: widget.onShare,
                      icon: const Icon(Icons.share_rounded),
                      label: const Text(
                        'Share this item',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.primary,
                        side: BorderSide(color: theme.colorScheme.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),

                  // WhatsApp unavailable message
                  if (!widget.orderingEnabled) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Ordering is currently unavailable for this business.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme
                            .colorScheme
                            .onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// MODELS
// =============================================================================

class _PublicMenuItem {
  const _PublicMenuItem({
    required this.item,
    required this.categoryName,
    required this.selectionId,
  });

  final MenuItemResponse item;
  final String? categoryName;
  final String selectionId;
}

class _PublicTerminology {
  const _PublicTerminology({
    required this.collectionTitle,
    required this.itemTitle,
    required this.description,
  });

  final String collectionTitle;
  final String itemTitle;
  final String description;
}

_PublicTerminology _terminologyFor(
    String businessType,
    ) {
  switch (businessType.trim().toUpperCase()) {
    case 'FOOD':
      return const _PublicTerminology(
        collectionTitle: 'Menu',
        itemTitle: 'Item',
        description:
        'Explore the latest menu and available items.',
      );

    case 'HOTEL':
      return const _PublicTerminology(
        collectionTitle: 'Menu',
        itemTitle: 'Item',
        description:
        'Explore rooms, food and available offerings.',
      );

    case 'SERVICES':
      return const _PublicTerminology(
        collectionTitle: 'Services',
        itemTitle: 'Service',
        description:
        'Explore available services and offerings.',
      );

    case 'RETAIL':
    case 'ECOMMERCE':
      return const _PublicTerminology(
        collectionTitle: 'Catalog',
        itemTitle: 'Product',
        description:
        'Browse available products and offerings.',
      );

    case 'PERSONAL_BRAND':
      return const _PublicTerminology(
        collectionTitle: 'Catalog',
        itemTitle: 'Item',
        description:
        'Explore products, services and offerings.',
      );

    case 'OTHER':
    default:
      return const _PublicTerminology(
        collectionTitle: 'Catalog',
        itemTitle: 'Item',
        description:
        'Explore products, services and offerings.',
      );
  }
}

// =============================================================================
// VEG INDICATOR
// =============================================================================

class _VegIndicator extends StatelessWidget {
  const _VegIndicator({
    required this.veg,
  });

  final bool veg;

  @override
  Widget build(BuildContext context) {
    final color = veg ? Colors.green : Colors.red;

    return Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        border: Border.all(
          color: color,
          width: 1.4,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

// =============================================================================
// COMPACT BADGE
// =============================================================================

class _CompactBadge extends StatelessWidget {
  const _CompactBadge({
    required this.label,
    required this.icon,
    this.color,
  });

  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: accent,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SCROLL BEHAVIOR
// =============================================================================

class _PublicMenuScrollBehavior
    extends MaterialScrollBehavior {
  const _PublicMenuScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
