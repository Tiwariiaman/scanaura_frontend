import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/ai_category.dart';
import '../data/models/ai_menu_item.dart';
import '../data/models/ai_menu_response.dart';
import 'ai_import_review_screen.dart';
import 'providers/ai_import_notifier.dart';

class AiImportPasteScreen extends ConsumerStatefulWidget {
  const AiImportPasteScreen({super.key});

  @override
  ConsumerState<AiImportPasteScreen> createState() =>
      _AiImportPasteScreenState();
}

class _AiImportPasteScreenState extends ConsumerState<AiImportPasteScreen> {
  final _textController = TextEditingController();
  bool _parsing = false;

  static const _prompt = '''You are extracting a menu/catalogue from the image or PDF I upload. BUSINESS TYPE: [FOOD / HOTEL / RETAIL / ECOMMERCE / SERVICES / PERSONAL BRAND / OTHER].

Read the uploaded source carefully and extract every real item exactly. Do not summarize, omit rows, invent content, or guess prices. Preserve names, descriptions, category names, and each real size/variant as separate items when prices differ.

Return ONLY valid JSON in this exact structure:
{
  "categories": [
    {
      "categoryName": "Category name",
      "items": [
        {
          "name": "Exact item name",
          "description": "Exact description or empty string",
          "price": 120,
          "veg": true
        }
      ]
    }
  ]
}

RULES:
- For price, return a number only when the source clearly shows it. If missing, unreadable, or not applicable, return null. Never convert a missing price to 0.
- Extract every item and keep categories. If no category is shown, use "Uncategorized".
- Do not include taxes, page numbers, address, phone numbers, or decorative text as items.
- Preserve spelling except obvious OCR errors where the intended text is certain.
- Do not combine multiple variant prices into one item. Create one item per clearly identified variant and map each price accurately.
- ONLY when BUSINESS TYPE is FOOD: include "veg" as a Boolean. Default to true unless the source clearly marks the item non-vegetarian; set false only when clearly marked non-vegetarian. Never output null for veg in FOOD.
- For every non-FOOD business type: omit the "veg" field completely.
- Output JSON only. No markdown fences, explanations, or extra text.''';

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _copyPrompt() async {
    await Clipboard.setData(const ClipboardData(text: _prompt));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Prompt copied. Paste it into ChatGPT or Gemini.'),
      ),
    );
  }

  Future<void> _parseAndReview() async {
    if (_parsing) return;
    setState(() => _parsing = true);
    try {
      final response = _parseMenuText(_textController.text);
      final count = response.categories.fold<int>(
        0,
        (sum, category) => sum + category.items.length,
      );
      if (count == 0) {
        throw const FormatException(
          'No valid items found. Check that each row has a category and title.',
        );
      }

      ref
          .read(aiImportNotifierProvider.notifier)
          .setManualMenuResponse(response);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AiImportReviewScreen(menuResponse: response),
        ),
      );
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not read that text. Use the provided table format or JSON.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  AiMenuResponse _parseMenuText(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      throw const FormatException('Paste the generated menu text first.');
    }

    // Accept JSON from ChatGPT/Gemini or ScanAura's own AI response format.
    final jsonStart = text.indexOf('{');
    final jsonEnd = text.lastIndexOf('}');
    if (jsonStart >= 0 && jsonEnd > jsonStart) {
      try {
        final decoded = jsonDecode(text.substring(jsonStart, jsonEnd + 1));
        if (decoded is Map<String, dynamic>) {
          final response = _fromJsonMap(decoded);
          if (response.categories.any((category) => category.items.isNotEmpty)) {
            return response;
          }
        }
      } catch (_) {
        // Try parsing it as a Markdown table below.
      }
    }
    return _parseTable(text);
  }

  AiMenuResponse _fromJsonMap(Map<String, dynamic> json) {
    final rawCategories = json['categories'];
    final categories = <AiCategory>[];
    if (rawCategories is List) {
      for (final rawCategory in rawCategories) {
        if (rawCategory is! Map) continue;
        final rawCategoryName = rawCategory['categoryName'] ??
            rawCategory['category'] ??
            rawCategory['name'] ??
            'Uncategorized';
        final categoryName = rawCategoryName.toString().trim();
        final rawItems = rawCategory['items'];
        final items = <AiMenuItem>[];
        if (rawItems is List) {
          for (final rawItem in rawItems) {
            if (rawItem is! Map) continue;
            final name = (rawItem['name'] ??
                    rawItem['title'] ??
                    rawItem['item'] ??
                    '')
                .toString()
                .trim();
            if (name.isEmpty) continue;
            items.add(
              AiMenuItem(
                name: name,
                description: _nullableText(rawItem['description']),
                price: _parsePrice(rawItem['price']),
                veg: rawItem['veg'] is bool ? rawItem['veg'] as bool : null,
              ),
            );
          }
        }
        if (items.isNotEmpty) {
          categories.add(
            AiCategory(
              categoryName: categoryName.isEmpty
                  ? 'Uncategorized'
                  : categoryName,
              items: items,
            ),
          );
        }
      }
      return AiMenuResponse(categories: categories);
    }

    // Also accept a flat JSON array: {"items":[{"category":"Drinks", ...}]}
    final rawItems = json['items'];
    if (rawItems is List) {
      final grouped = <String, List<AiMenuItem>>{};
      for (final rawItem in rawItems) {
        if (rawItem is! Map) continue;
        final name = (rawItem['title'] ??
                rawItem['name'] ??
                rawItem['item'] ??
                '')
            .toString()
            .trim();
        if (name.isEmpty) continue;
        final category = (rawItem['category'] ??
                rawItem['categoryName'] ??
                'Uncategorized')
            .toString()
            .trim();
        grouped.putIfAbsent(
          category.isEmpty ? 'Uncategorized' : category,
          () => <AiMenuItem>[],
        ).add(
          AiMenuItem(
            name: name,
            description: _nullableText(rawItem['description']),
            price: _parsePrice(rawItem['price']),
            veg: rawItem['veg'] is bool ? rawItem['veg'] as bool : null,
          ),
        );
      }
      return AiMenuResponse(
        categories: grouped.entries
            .map((entry) => AiCategory(categoryName: entry.key, items: entry.value))
            .toList(),
      );
    }
    return const AiMenuResponse(categories: []);
  }

  AiMenuResponse _parseTable(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('```'))
        .toList();
    if (lines.isEmpty) return const AiMenuResponse(categories: []);

    final delimiter = lines.any((line) => line.contains('|')) ? '|' : '\t';
    List<String> cells(String line) {
      var normalized = line.trim();
      if (delimiter == '|') {
        if (normalized.startsWith('|')) {
          normalized = normalized.substring(1);
        }
        if (normalized.endsWith('|')) {
          normalized = normalized.substring(0, normalized.length - 1);
        }
      }
      return normalized
          .split(delimiter)
          .map((cell) => cell.trim().replaceAll(
                RegExp(r'^\*\*(.*?)\*\*$'),
                r'$1',
              ))
          .toList();
    }

    var headerIndex = -1;
    var headers = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final candidate = cells(lines[i])
          .map((cell) => cell.toLowerCase().replaceAll(RegExp(r'[^a-z]'), ''))
          .toList();
      final hasTitle = candidate.any(
        (value) => ['title', 'name', 'item', 'product', 'menuitem'].contains(value),
      );
      final hasCategory = candidate.any(
        (value) => value.contains('category') || value == 'section',
      );
      if (hasTitle && hasCategory) {
        headerIndex = i;
        headers = candidate;
        break;
      }
    }
    if (headerIndex < 0) {
      throw const FormatException(
        'Header row not found. Use: Category | Title | Description | Price.',
      );
    }

    int indexOf(List<String> names) => headers.indexWhere(
          (value) => names.contains(value) || names.any(value.contains),
        );
    final categoryIndex = indexOf(['category', 'section']);
    final titleIndex = indexOf(['title', 'name', 'item', 'product', 'menuitem']);
    final descriptionIndex = indexOf(['description', 'details', 'summary']);
    final priceIndex = indexOf(['price', 'amount', 'cost']);
    if (categoryIndex < 0 || titleIndex < 0) {
      throw const FormatException('Both Category and Title columns are required.');
    }

    final grouped = <String, List<AiMenuItem>>{};
    for (var i = headerIndex + 1; i < lines.length; i++) {
      final row = cells(lines[i]);
      if (row.every((cell) => RegExp(r'^:?-{3,}:?$').hasMatch(cell))) continue;
      if (row.length <= titleIndex) continue;
      final title = _cleanCell(row[titleIndex]);
      if (title.isEmpty || title.toLowerCase() == 'title') continue;
      final category = categoryIndex < row.length
          ? _cleanCell(row[categoryIndex])
          : 'Uncategorized';
      final description = descriptionIndex >= 0 && descriptionIndex < row.length
          ? _nullableText(_cleanCell(row[descriptionIndex]))
          : null;
      final price = priceIndex >= 0 && priceIndex < row.length
          ? _parsePrice(row[priceIndex])
          : null;
      grouped.putIfAbsent(
        category.isEmpty ? 'Uncategorized' : category,
        () => <AiMenuItem>[],
      ).add(AiMenuItem(name: title, description: description, price: price));
    }
    return AiMenuResponse(
      categories: grouped.entries
          .map((entry) => AiCategory(categoryName: entry.key, items: entry.value))
          .toList(),
    );
  }

  String _cleanCell(String value) =>
      value.replaceAll('**', '').replaceAll('`', '').trim();

  String? _nullableText(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    if (text.isEmpty ||
        ['na', 'n/a', 'null', 'none', 'unknown', '-'].contains(text.toLowerCase())) {
      return null;
    }
    return text;
  }

  double? _parsePrice(Object? value) {
    if (value == null) return null;
    final text = value
        .toString()
        .trim()
        .replaceAll(',', '')
        .replaceAll('₹', '')
        .replaceAll('INR', '')
        .trim();
    if (text.isEmpty ||
        ['na', 'n/a', 'null', 'none', 'unknown', '-', 'not available', 'price unavailable']
            .contains(text.toLowerCase())) {
      return null;
    }
    final match = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(text);
    final price = match == null ? null : double.tryParse(match.group(0)!);
    return price != null && price > 0 ? price : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Paste AI Menu Text')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.94, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) => Transform.scale(
                scale: scale,
                child: child,
              ),
              child: Card(
                elevation: 2,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Generate with ChatGPT or Gemini',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '1. Copy the prompt. 2. Upload the menu image/PDF to ChatGPT or Gemini and paste the prompt. 3. Copy its JSON response and paste it below.',
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Text imports are unlimited and do not use your AI image/PDF import allowance.',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _copyPrompt,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy extraction prompt'),
                    ),
                  ],
                ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _textController,
              minLines: 12,
              maxLines: 24,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Paste generated menu text',
                hintText: 'Paste the JSON returned by ChatGPT or Gemini here…',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Price can be a number, blank, or NA. Missing prices are saved as null and displayed as NA.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _parsing ? null : _parseAndReview,
                icon: _parsing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.table_rows_rounded),
                label: Text(_parsing ? 'Reading menu...' : 'Review Items & Save in Bulk'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
