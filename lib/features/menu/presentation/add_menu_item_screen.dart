import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/image_upload_service.dart';
import '../../../core/providers/app_providers.dart';

import '../../../core/utils/image_compression_helper.dart';
import '../../business/presentation/providers/business_notifier.dart';
import '../data/models/catalog_request.dart';
import '../data/models/catalog_response.dart';
import 'providers/menu_notifier.dart';
import 'providers/menu_state.dart';

class AddMenuItemScreen extends ConsumerStatefulWidget {
  const AddMenuItemScreen({
    super.key,
    this.item,
  });

  final CatalogResponse? item;

  bool get isEditing => item != null;

  @override
  ConsumerState<AddMenuItemScreen> createState() =>
      _AddMenuItemScreenState();
}

class _AddMenuItemScreenState
    extends ConsumerState<AddMenuItemScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _originalPriceController;
  late final TextEditingController _offerPriceController;
  late final TextEditingController _displayOrderController;

  String? _categoryId;

  bool _veg = true;
  bool _available = true;
  bool _active = true;
  bool _bestSeller = false;
  bool _recommended = false;

  String? _imageUrl;
  String? _imagePublicId;

  bool _imageRemoved = false;
  bool _isUploadingImage = false;
  final List<TextEditingController> _variantNameControllers = [];
  final List<TextEditingController> _variantPriceControllers = [];
  final List<TextEditingController> _variantOfferControllers = [];

  @override
  void initState() {
    super.initState();

    final item = widget.item;

    _nameController = TextEditingController(
      text: item?.name ?? '',
    );

    _descriptionController = TextEditingController(
      text: item?.description ?? '',
    );

    _originalPriceController = TextEditingController(
      text: item?.originalPrice?.toString() ?? '',
    );
    _offerPriceController = TextEditingController(
      text: item?.offerPrice?.toString() ?? '',
    );

    _displayOrderController = TextEditingController(
      text: item?.displayOrder.toString() ?? '0',
    );

    _categoryId = item?.categoryId;

    _veg = item?.veg ?? true;
    _available = item?.available ?? true;
    _active = item?.active ?? true;
    _bestSeller = item?.bestSeller ?? false;
    _recommended = item?.recommended ?? false;

    _imageUrl = item?.imageUrl;
    for (final variant in item?.variants ?? const <Map<String, dynamic>>[]) {
      _variantNameControllers.add(TextEditingController(text: variant['name']?.toString() ?? ''));
      _variantPriceControllers.add(TextEditingController(text: (variant['originalPrice'] ?? variant['price'])?.toString() ?? ''));
      _variantOfferControllers.add(TextEditingController(text: variant['offerPrice']?.toString() ?? ''));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _originalPriceController.dispose();
    _offerPriceController.dispose();
    _displayOrderController.dispose();
    for (final controller in _variantNameControllers) { controller.dispose(); }
    for (final controller in _variantPriceControllers) { controller.dispose(); }
    for (final controller in _variantOfferControllers) { controller.dispose(); }

    super.dispose();
  }

  // ============================================================
  // BUSINESS TYPE
  // ============================================================

  bool get _isFoodBusiness {
    final business = ref
        .read(
      businessNotifierProvider,
    )
        .business;

    return business?.businessType.trim().toUpperCase() == 'FOOD';
  }

  // ============================================================
  // IMAGE UPLOAD
  // ============================================================

  Future<void> _pickAndUploadImage() async {
    if (_isUploadingImage) {
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        return;
      }

      final file = result.files.first;

      if (file.bytes == null || file.bytes!.isEmpty) {
        _showMessage(
          'Unable to read the selected image.',
        );
        return;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _isUploadingImage = true;
      });

      final Uint8List compressedBytes =
      await ImageCompressionHelper.compressLogo(
        file.bytes!,
      );

      if (!mounted) {
        return;
      }

      final apiClient = ref.read(apiClientProvider);

      final imageUploadService = ImageUploadService(
        apiClient: apiClient,
      );

      final uploadResponse =
      await imageUploadService.uploadCatalogImage(
        compressedBytes,
        file.name,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _imageUrl = uploadResponse.imageUrl;
        _imagePublicId = uploadResponse.publicId;
        _imageRemoved = false;
      });

      _showMessage(
        'Image uploaded successfully.',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      final message = e
          .toString()
          .replaceFirst(
        'Exception: ',
        '',
      );

      _showMessage(
        message.isEmpty
            ? 'Image upload failed.'
            : message,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(message),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      menuNotifierProvider,
    );

    final businessState = ref.watch(
      businessNotifierProvider,
    );

    final showVegOption =
        businessState.business?.businessType
            .trim()
            .toUpperCase() ==
            'FOOD';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing
              ? 'Edit Item'
              : 'Add Item',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (
              context,
              constraints,
              ) {
            final width = constraints.maxWidth;

            final horizontalPadding = width < 360
                ? 12.0
                : width < 600
                ? 16.0
                : 20.0;

            return Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                ScrollViewKeyboardDismissBehavior
                    .onDrag,
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  16,
                  horizontalPadding,
                  32,
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 760,
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                        children: [
                          // ==================================================
                          // ITEM IMAGE
                          // ==================================================

                          _buildImageSection(context),

                          const SizedBox(
                            height: 20,
                          ),

                          // ==================================================
                          // ITEM INFORMATION
                          // ==================================================

                          _sectionTitle(
                            context,
                            'Item Information',
                          ),

                          const SizedBox(
                            height: 14,
                          ),

                          TextFormField(
                            controller:
                            _nameController,
                            textInputAction:
                            TextInputAction.next,
                            textCapitalization:
                            TextCapitalization.words,
                            decoration:
                            const InputDecoration(
                              labelText: 'Item name',
                              hintText:
                              'e.g. Product or Service Name',
                              prefixIcon: Icon(
                                Icons
                                    .inventory_2_outlined,
                              ),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Item name is required';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(
                            height: 16,
                          ),

                          TextFormField(
                            controller:
                            _descriptionController,
                            maxLines: 3,
                            textCapitalization:
                            TextCapitalization.sentences,
                            decoration:
                            const InputDecoration(
                              labelText: 'Description',
                              hintText:
                              'Describe this item',
                              prefixIcon: Icon(
                                Icons
                                    .description_outlined,
                              ),
                              alignLabelWithHint:
                              true,
                            ),
                          ),

                          const SizedBox(
                            height: 16,
                          ),

                          // ==================================================
                          // PRICE + ORDER
                          // ==================================================

                          LayoutBuilder(
                            builder: (
                                context,
                                rowConstraints,
                                ) {
                              if (rowConstraints
                                  .maxWidth <
                                  500) {
                                return Column(
                                  children: [
                                    _priceFields(),
                                    const SizedBox(
                                      height: 16,
                                    ),
                                    _displayOrderField(),
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                                children: [
                                  Expanded(
                                    child:
                                    _priceFields(),
                                  ),
                                  const SizedBox(
                                    width: 16,
                                  ),
                                  SizedBox(
                                    width: 180,
                                    child:
                                    _displayOrderField(),
                                  ),
                                ],
                              );
                            },
                          ),

                          const SizedBox(
                            height: 16,
                          ),

                          // ==================================================
                          // CATEGORY
                          // ==================================================

                          _sectionTitle(context, 'Sizes / Varieties'),
                          const SizedBox(height: 6),
                          Text('Add options such as Half / Full, Regular / Large, or S / M / L. Each option has its own price.', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 10),
                          ...List.generate(_variantNameControllers.length, (index) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(children: [
                              Expanded(child: TextFormField(controller: _variantNameControllers[index], decoration: const InputDecoration(labelText: 'Option name', hintText: 'Half / Large'))),
                              const SizedBox(width: 8),
                              SizedBox(width: 120, child: TextFormField(controller: _variantPriceControllers[index], keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price', prefixText: '₹'))),
                              const SizedBox(width: 8),
                              SizedBox(width: 120, child: TextFormField(controller: _variantOfferControllers[index], keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Offer', prefixText: '₹'))),
                              IconButton(tooltip: 'Remove option', onPressed: () => setState(() { _variantNameControllers.removeAt(index).dispose(); _variantPriceControllers.removeAt(index).dispose(); _variantOfferControllers.removeAt(index).dispose(); }), icon: const Icon(Icons.delete_outline)),
                            ]),
                          )),
                          OutlinedButton.icon(
                            onPressed: () => setState(() { _variantNameControllers.add(TextEditingController()); _variantPriceControllers.add(TextEditingController()); _variantOfferControllers.add(TextEditingController()); }),
                            icon: const Icon(Icons.add), label: const Text('Add size / variety'),
                          ),
                          const SizedBox(height: 20),
                          _buildCategoryDropdown(
                            state,
                          ),

                          const SizedBox(
                            height: 20,
                          ),

                          // ==================================================
                          // OPTIONS
                          // ==================================================

                          _sectionTitle(
                            context,
                            'Options',
                          ),

                          const SizedBox(
                            height: 8,
                          ),

                          // --------------------------------------------------
                          // VEG / NON-VEG — FOOD ONLY
                          // --------------------------------------------------

                          if (showVegOption)
                            _buildOptionCard(
                              context,
                              icon:
                              Icons.eco_outlined,
                              title:
                              'Vegetarian',
                              subtitle:
                              'Mark this item as vegetarian.',
                              value: _veg,
                              activeColor:
                              Colors.green,
                              onChanged:
                                  (value) {
                                setState(() {
                                  _veg = value;
                                });
                              },
                            ),

                          // --------------------------------------------------
                          // AVAILABLE
                          // --------------------------------------------------

                          _buildOptionCard(
                            context,
                            icon: Icons
                                .visibility_outlined,
                            title: 'Available',
                            subtitle:
                            'Turn off to hide this item from customers.',
                            value: _available,
                            activeColor:
                            Theme.of(context)
                                .colorScheme
                                .primary,
                            onChanged:
                                (value) {
                              setState(() {
                                _available = value;
                              });
                            },
                          ),

                          // --------------------------------------------------
                          // ACTIVE STATUS
                          // --------------------------------------------------

                          _buildOptionCard(
                            context,
                            icon: Icons.toggle_on_outlined,
                            title: 'Active',
                            subtitle: 'Turn off to disable this product in the business catalogue.',
                            value: _active,
                            activeColor: Theme.of(context).colorScheme.primary,
                            onChanged: (value) {
                              setState(() => _active = value);
                            },
                          ),

                          // --------------------------------------------------
                          // BEST SELLER
                          // --------------------------------------------------

                          _buildOptionCard(
                            context,
                            icon: Icons
                                .star_outline_rounded,
                            title: 'Best Seller',
                            subtitle:
                            'Highlight this item as a best seller.',
                            value: _bestSeller,
                            activeColor:
                            Colors.orange,
                            onChanged:
                                (value) {
                              setState(() {
                                _bestSeller = value;
                              });
                            },
                          ),

                          // --------------------------------------------------
                          // RECOMMENDED
                          // --------------------------------------------------

                          _buildOptionCard(
                            context,
                            icon: Icons
                                .thumb_up_alt_outlined,
                            title: 'Recommended',
                            subtitle:
                            'Mark this item as recommended.',
                            value: _recommended,
                            activeColor:
                            Theme.of(context)
                                .colorScheme
                                .primary,
                            onChanged:
                                (value) {
                              setState(() {
                                _recommended = value;
                              });
                            },
                          ),

                          const SizedBox(
                            height: 24,
                          ),

                          // ==================================================
                          // SAVE BUTTON
                          // ==================================================

                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child:
                            FilledButton.icon(
                              onPressed:
                              state.status ==
                                  MenuStatus.loading ||
                                  _isUploadingImage
                                  ? null
                                  : _saveItem,
                              icon: state.status ==
                                  MenuStatus.loading
                                  ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                CircularProgressIndicator(
                                  strokeWidth:
                                  2.3,
                                ),
                              )
                                  : Icon(
                                widget.isEditing
                                    ? Icons
                                    .save_outlined
                                    : Icons
                                    .check_rounded,
                              ),
                              label: Text(
                                state.status ==
                                    MenuStatus.loading
                                    ? widget.isEditing
                                    ? 'Saving Changes...'
                                    : 'Saving Item...'
                                    : widget.isEditing
                                    ? 'Save Changes'
                                    : 'Save Item',
                              ),
                            ),
                          ),

                          const SizedBox(
                            height: 12,
                          ),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child:
                            OutlinedButton(
                              onPressed:
                              state.status ==
                                  MenuStatus
                                      .loading ||
                                  _isUploadingImage
                                  ? null
                                  : () {
                                Navigator.of(
                                  context,
                                ).pop();
                              },
                              child:
                              const Text(
                                'Cancel',
                              ),
                            ),
                          ),

                          const SizedBox(
                            height: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ============================================================
  // IMAGE SECTION
  // ============================================================

  Widget _buildImageSection(
      BuildContext context,
      ) {
    final hasImage =
        _imageUrl != null &&
            _imageUrl!.trim().isNotEmpty &&
            !_imageRemoved;

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          context,
          'Item Image',
        ),

        const SizedBox(
          height: 12,
        ),

        if (hasImage)
          _buildExistingImageSection(
            context,
          )
        else
          _buildAddImageBox(
            context,
          ),

        if (_imageRemoved) ...[
          const SizedBox(
            height: 12,
          ),
          _buildImageRemovedNotice(
            context,
          ),
        ],
      ],
    );
  }

  // ============================================================
  // ADD IMAGE BOX
  // ============================================================

  Widget _buildAddImageBox(
      BuildContext context,
      ) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isUploadingImage
            ? null
            : _pickAndUploadImage,
        borderRadius:
        BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding:
          const EdgeInsets.symmetric(
            vertical: 32,
            horizontal: 20,
          ),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(16),
            border: Border.all(
              color: theme
                  .colorScheme
                  .outlineVariant,
            ),
            color: theme
                .colorScheme
                .surfaceContainerHighest
                .withValues(
              alpha: 0.25,
            ),
          ),
          child: Column(
            children: [
              if (_isUploadingImage)
                const SizedBox(
                  width: 34,
                  height: 34,
                  child:
                  CircularProgressIndicator(),
                )
              else
                Container(
                  width: 64,
                  height: 64,
                  decoration:
                  BoxDecoration(
                    color: theme
                        .colorScheme
                        .primary
                        .withValues(
                      alpha: 0.10,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),
                  ),
                  child: Icon(
                    Icons
                        .add_photo_alternate_outlined,
                    size: 32,
                    color: theme
                        .colorScheme
                        .primary,
                  ),
                ),

              const SizedBox(
                height: 12,
              ),

              Text(
                _isUploadingImage
                    ? 'Uploading image...'
                    : 'Add Item Image',
                style: theme
                    .textTheme
                    .titleSmall
                    ?.copyWith(
                  fontWeight:
                  FontWeight.w700,
                ),
              ),

              const SizedBox(
                height: 4,
              ),

              Text(
                _isUploadingImage
                    ? 'Please wait'
                    : 'Tap to select an image',
                style: theme
                    .textTheme
                    .bodySmall
                    ?.copyWith(
                  color: theme
                      .colorScheme
                      .onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EXISTING IMAGE
  // ============================================================

  Widget _buildExistingImageSection(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Card(
      clipBehavior:
      Clip.antiAlias,
      elevation: 0,
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  _imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (
                      _,
                      _,
                      _,
                      ) {
                    return Container(
                      color: theme
                          .colorScheme
                          .surfaceContainerHighest,
                      alignment:
                      Alignment.center,
                      child: Icon(
                        Icons
                            .broken_image_outlined,
                        size: 48,
                        color: theme
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                    );
                  },
                  loadingBuilder:
                      (
                      context,
                      child,
                      progress,
                      ) {
                    if (progress == null) {
                      return child;
                    }

                    return Container(
                      color: theme
                          .colorScheme
                          .surfaceContainerHighest,
                      alignment:
                      Alignment.center,
                      child:
                      const SizedBox(
                        width: 28,
                        height: 28,
                        child:
                        CircularProgressIndicator(
                          strokeWidth: 2.4,
                        ),
                      ),
                    );
                  },
                ),

                // ========================================================
                // REPLACE / EDIT IMAGE BUTTON
                // ========================================================

                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.black
                        .withValues(
                      alpha: 0.65,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      12,
                    ),
                    child: InkWell(
                      borderRadius:
                      BorderRadius.circular(
                        12,
                      ),
                      onTap:
                      _isUploadingImage
                          ? null
                          : _pickAndUploadImage,
                      child: Padding(
                        padding:
                        const EdgeInsets
                            .all(10),
                        child:
                        _isUploadingImage
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                          CircularProgressIndicator(
                            strokeWidth:
                            2,
                            color:
                            Colors.white,
                          ),
                        )
                            : const Icon(
                          Icons
                              .edit_outlined,
                          color:
                          Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding:
            const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.image_outlined,
                      size: 20,
                      color: theme
                          .colorScheme
                          .primary,
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          const Text(
                            'Item Image',
                            style: TextStyle(
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                          const SizedBox(
                            height: 3,
                          ),
                          Text(
                            'Tap the edit icon to replace this image.',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 12,
                ),

                // ========================================================
                // REPLACE BUTTON
                // ========================================================

                OutlinedButton.icon(
                  onPressed:
                  _isUploadingImage
                      ? null
                      : _pickAndUploadImage,
                  icon: _isUploadingImage
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(
                    Icons
                        .photo_camera_outlined,
                  ),
                  label: Text(
                    _isUploadingImage
                        ? 'Uploading...'
                        : 'Replace Image',
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                // ========================================================
                // REMOVE BUTTON
                // ========================================================

                OutlinedButton.icon(
                  onPressed:
                  _isUploadingImage
                      ? null
                      : _confirmRemoveImage,
                  icon: const Icon(
                    Icons
                        .delete_outline_rounded,
                  ),
                  label: const Text(
                    'Remove Image',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // IMAGE REMOVED NOTICE
  // ============================================================

  Widget _buildImageRemovedNotice(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Container(
      padding:
      const EdgeInsets.all(14),
      decoration:
      BoxDecoration(
        color: theme
            .colorScheme
            .errorContainer,
        borderRadius:
        BorderRadius.circular(14),
        border:
        Border.all(
          color: theme
              .colorScheme
              .error
              .withValues(
            alpha: 0.22,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .image_not_supported_outlined,
            color: theme
                .colorScheme
                .onErrorContainer,
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'Image will be removed',
                  style: TextStyle(
                    fontWeight:
                    FontWeight.w700,
                    color: theme
                        .colorScheme
                        .onErrorContainer,
                  ),
                ),
                const SizedBox(
                  height: 3,
                ),
                Text(
                  'Save the item to permanently remove the image from this menu item.',
                  style: TextStyle(
                    fontSize: 13,
                    color: theme
                        .colorScheme
                        .onErrorContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(
            width: 8,
          ),
          IconButton(
            tooltip:
            'Undo remove',
            onPressed: _isUploadingImage
                ? null
                : () {
              setState(() {
                _imageRemoved = false;
              });
            },
            icon: const Icon(
              Icons.undo_rounded,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REMOVE IMAGE
  // ============================================================

  Future<void> _confirmRemoveImage() async {
    final confirmed =
    await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) {
        return AlertDialog(
          title:
          const Text(
            'Remove Image?',
          ),
          content:
          const Text(
            'This will remove the image from this menu item. The image file itself will not be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(false);
              },
              child:
              const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(true);
              },
              child:
              const Text(
                'Remove',
              ),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        confirmed != true) {
      return;
    }

    setState(() {
      _imageUrl = null;
      _imagePublicId = null;
      _imageRemoved = true;
    });
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _sectionTitle(
      BuildContext context,
      String title,
      ) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleLarge
          ?.copyWith(
        fontWeight:
        FontWeight.w700,
      ),
    );
  }

  // ============================================================
  // PRICE FIELD
  // ============================================================

  Widget _priceFields() {
    Widget field({required TextEditingController controller, required String label, required String hint, required bool isOffer}) {
      return TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: '₹ ',
          prefixIcon: const Icon(Icons.currency_rupee_outlined),
        ),
        validator: (value) {
          final raw = (value ?? '').trim();
          if (raw.isEmpty) {
            if (isOffer && _originalPriceController.text.trim().isNotEmpty) return null;
            if (!isOffer && _offerPriceController.text.trim().isNotEmpty) {
              return 'Original price is required for an offer';
            }
            return null;
          }
          final parsed = double.tryParse(raw);
          if (parsed == null || parsed <= 0) return 'Enter a valid price greater than zero';
          if (isOffer) {
            final original = double.tryParse(_originalPriceController.text.trim());
            if (original == null) return 'Enter original price first';
            if (parsed > original) return 'Offer price cannot exceed original price';
          }
          return null;
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 420) {
              return Column(
                children: [
                  field(controller: _originalPriceController, label: 'Original price (optional)', hint: 'e.g. 500', isOffer: false),
                  const SizedBox(height: 12),
                  field(controller: _offerPriceController, label: 'Offer price (optional)', hint: 'e.g. 399', isOffer: true),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: field(controller: _originalPriceController, label: 'Original price (optional)', hint: 'e.g. 500', isOffer: false)),
                const SizedBox(width: 12),
                Expanded(child: field(controller: _offerPriceController, label: 'Offer price (optional)', hint: 'e.g. 399', isOffer: true)),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        Text(
          'Leave both blank if the price is not available. Offer price must not exceed original price.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  // ============================================================
  // DISPLAY ORDER
  // ============================================================

  Widget _displayOrderField() {
    return TextFormField(
      controller:
      _displayOrderController,
      keyboardType:
      TextInputType.number,
      textInputAction:
      TextInputAction.next,
      decoration:
      const InputDecoration(
        labelText:
        'Display order',
        hintText: '0',
        prefixIcon:
        Icon(
          Icons
              .format_list_numbered_rounded,
        ),
      ),
      validator: (value) {
        final order =
        int.tryParse(
          value?.trim() ?? '',
        );

        if (order == null ||
            order < 0) {
          return 'Enter a valid order';
        }

        return null;
      },
    );
  }

  // ============================================================
  // CATEGORY
  // ============================================================

  Widget _buildCategoryDropdown(
      MenuState state,
      ) {
    if (state.categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return DropdownButtonFormField<String?>(
      initialValue: _categoryId,
      isExpanded: true,
      decoration:
      const InputDecoration(
        labelText: 'Category',
        prefixIcon:
        Icon(
          Icons.category_outlined,
        ),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text(
            'No category',
          ),
        ),
        ...state.categories.map(
              (category) {
            return DropdownMenuItem<String?>(
              value: category.id,
              child: Text(
                category.name,
                maxLines: 1,
                overflow:
                TextOverflow.ellipsis,
              ),
            );
          },
        ),
      ],
      onChanged: (value) {
        setState(() {
          _categoryId = value;
        });
      },
    );
  }

  // ============================================================
  // OPTION CARD
  // ============================================================

  Widget _buildOptionCard(
      BuildContext context, {
        required IconData icon,
        required String title,
        required String subtitle,
        required bool value,
        required Color activeColor,
        required ValueChanged<bool>
        onChanged,
      }) {
    return Card(
      elevation: 0,
      margin:
      const EdgeInsets.only(
        bottom: 10,
      ),
      child:
      SwitchListTile.adaptive(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 4,
        ),
        secondary:
        Container(
          width: 40,
          height: 40,
          alignment:
          Alignment.center,
          decoration:
          BoxDecoration(
            color: activeColor
                .withValues(
              alpha: 0.10,
            ),
            borderRadius:
            BorderRadius.circular(
              10,
            ),
          ),
          child:
          Icon(
            icon,
            color: activeColor,
            size: 21,
          ),
        ),
        title: Text(
          title,
          style:
          const TextStyle(
            fontWeight:
            FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow:
          TextOverflow.ellipsis,
        ),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  // ============================================================
  // SAVE ITEM
  // ============================================================

  Future<void> _saveItem() async {
    if (!_formKey.currentState!
        .validate()) {
      return;
    }

    if (_isUploadingImage) {
      _showMessage(
        'Please wait for the image upload to finish.',
      );
      return;
    }

    final originalPrice = double.tryParse(_originalPriceController.text.trim());
    final offerPrice = double.tryParse(_offerPriceController.text.trim());
    final effectivePrice = offerPrice ?? originalPrice;

    final displayOrder =
        int.tryParse(
          _displayOrderController
              .text
              .trim(),
        ) ??
            0;

    final String? imageUrl =
    _imageRemoved
        ? null
        : _imageUrl;

    // For non-food businesses the
    // vegetarian field is not user-facing.
    // We keep sending the existing backend
    // field for compatibility.
    final showVegOption =
        _isFoodBusiness;

    final request =
    CatalogRequest(
      categoryId: _categoryId,
      name:
      _nameController.text.trim(),
      description:
      _descriptionController
          .text
          .trim(),
      price: effectivePrice,
      originalPrice: originalPrice,
      offerPrice: offerPrice,
      imageUrl: imageUrl,
      veg: showVegOption
          ? _veg
          : true,
      available: _available,
      active: _active,
      bestSeller: _bestSeller,
      recommended: _recommended,
      displayOrder: displayOrder,
      variants: List.generate(_variantNameControllers.length, (index) {
        final original = double.tryParse(_variantPriceControllers[index].text.trim()) ?? 0;
        final offer = double.tryParse(_variantOfferControllers[index].text.trim());
        return <String, dynamic>{
          'name': _variantNameControllers[index].text.trim(),
          'originalPrice': original,
          'offerPrice': offer,
          'price': offer ?? original,
          'active': true,
          'displayOrder': index,
        };
      }).where((variant) => (variant['name'] as String).isNotEmpty && (variant['originalPrice'] as double) > 0).toList(),
    );

    final notifier =
    ref.read(
      menuNotifierProvider.notifier,
    );

    final success = widget.isEditing
        ? await notifier.updateCatalog(
      widget.item!.id,
      request,
    )
        : await notifier.createCatalog(
      request,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          content: Text(
            widget.isEditing
                ? 'Item updated successfully.'
                : 'Item added successfully.',
          ),
        ),
      );

      Navigator.of(context).pop();

      return;
    }

    final error = ref
        .read(
      menuNotifierProvider,
    )
        .errorMessage;

    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          content: Text(error),
        ),
      );
    }
  }
}