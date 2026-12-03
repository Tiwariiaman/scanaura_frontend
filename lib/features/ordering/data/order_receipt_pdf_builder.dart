import 'dart:convert';
import 'dart:typed_data';

/// Small dependency-free PDF receipt generator. Uses standard PDF Helvetica so
/// the receipt can be opened on mobile, desktop and web without font assets.
class OrderReceiptPdfBuilder {
  static Uint8List build(Map<String, dynamic> order) {
    final items = (order['items'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    const pageSize = 18;
    final pages = <List<Map<String, dynamic>>>[];
    if (items.isEmpty) {
      pages.add(const []);
    } else {
      for (var i = 0; i < items.length; i += pageSize) {
        pages.add(items.skip(i).take(pageSize).toList(growable: false));
      }
    }

    final objects = <int, String>{};
    objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
    objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';
    final pageRefs = <String>[];

    for (var index = 0; index < pages.length; index++) {
      final pageObject = 4 + index * 2;
      final streamObject = pageObject + 1;
      pageRefs.add('$pageObject 0 R');
      final content = _pageContent(
        order,
        pages[index],
        index,
        pages.length,
        index == pages.length - 1,
      );
      final contentBytes = ascii.encode(content);
      objects[pageObject] =
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 3 0 R >> >> /Contents $streamObject 0 R >>';
      objects[streamObject] =
          '<< /Length ${contentBytes.length} >>\nstream\n$content\nendstream';
    }
    objects[2] =
        '<< /Type /Pages /Kids [${pageRefs.join(' ')}] /Count ${pages.length} >>';

    final output = StringBuffer('%PDF-1.4\n%ScanAuraReceipt\n');
    final maxObjectId = objects.keys.reduce((a, b) => a > b ? a : b);
    final offsets = List<int>.filled(maxObjectId + 1, 0);
    var currentOffset = ascii.encode(output.toString()).length;
    for (var id = 1; id <= maxObjectId; id++) {
      final object = objects[id];
      if (object == null) {
        throw StateError('PDF receipt object $id is missing.');
      }
      offsets[id] = currentOffset;
      final block = '$id 0 obj\n$object\nendobj\n';
      output.write(block);
      currentOffset += ascii.encode(block).length;
    }
    final xrefOffset = currentOffset;
    output.write('xref\n0 ${maxObjectId + 1}\n');
    output.write('0000000000 65535 f \n');
    for (var id = 1; id <= maxObjectId; id++) {
      output.write('${offsets[id].toString().padLeft(10, '0')} 00000 n \n');
    }
    output.write('trailer\n<< /Size ${maxObjectId + 1} /Root 1 0 R >>\n');
    output.write('startxref\n$xrefOffset\n%%EOF');
    return Uint8List.fromList(ascii.encode(output.toString()));
  }

  static String _pageContent(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> items,
    int pageIndex,
    int pageCount,
    bool finalPage,
  ) {
    final b = StringBuffer();
    final business = _value(order, 'businessName', 'Business');
    final address = [
      _value(order, 'businessAddress', ''),
      _value(order, 'businessCity', ''),
      _value(order, 'businessState', ''),
      _value(order, 'businessPincode', ''),
      _value(order, 'businessCountry', ''),
    ].where((value) => value.isNotEmpty).join(', ');
    final orderNo = _value(order, 'orderNumber', '—');
    final customer = _value(order, 'customerName', 'Customer');
    final phone = _value(order, 'customerPhone', '—');
    final fulfilment = _pretty(_value(order, 'fulfilmentType', '—'));
    final payment = _pretty(_value(order, 'paymentMethod', '—'));
    final status = _pretty(_value(order, 'status', 'PENDING'));

    _fill(b, .055, .16, .17);
    _rect(b, 36, 744, 523, 62);
    _text(b, 52, 785, 9, 'SCAN AURA  /  ORDER RECEIPT', color: '1 1 1');
    _text(b, 52, 758, 18, business, color: '1 1 1');
    _text(b, 40, 725, 9, 'Receipt no.  $orderNo', bold: true);
    _text(
      b,
      40,
      709,
      8,
      'Date  ${_prettyDate(_value(order, 'createdAt', ''))}',
    );
    _text(
      b,
      555,
      725,
      8,
      'Page ${pageIndex + 1} of $pageCount',
      alignRight: true,
    );

    _fill(b, .95, .96, .96);
    _rect(b, 36, 625, 523, 65);
    _text(b, 50, 672, 8, 'BILLED TO', color: '.30 .36 .36', bold: true);
    _text(b, 50, 654, 11, customer, bold: true);
    _text(b, 50, 638, 8, 'Phone  $phone');
    _text(b, 330, 672, 8, 'ORDER DETAILS', color: '.30 .36 .36', bold: true);
    _text(b, 330, 654, 9, 'Type  $fulfilment');
    _text(
      b,
      330,
      638,
      8,
      'Payment  $payment  /  ${_pretty(_value(order, 'paymentStatus', 'PENDING'))}',
    );
    if (address.isNotEmpty) _text(b, 40, 610, 8, address);

    _fill(b, .055, .16, .17);
    _rect(b, 36, 576, 523, 22);
    _text(b, 48, 584, 8, 'ITEM', color: '1 1 1', bold: true);
    _text(b, 385, 584, 8, 'QTY', color: '1 1 1', bold: true, alignRight: true);
    _text(
      b,
      462,
      584,
      8,
      'PRICE',
      color: '1 1 1',
      bold: true,
      alignRight: true,
    );
    _text(
      b,
      546,
      584,
      8,
      'AMOUNT',
      color: '1 1 1',
      bold: true,
      alignRight: true,
    );

    var y = 556;
    for (var i = 0; i < items.length; i++) {
      if (i.isEven) {
        _fill(b, .975, .98, .98);
        _rect(b, 36, y - 5, 523, 19);
      }
      final item = items[i];
      final name = _value(item, 'itemName', 'Item');
      final qty = _number(item['quantity']).toString();
      final unit = _money(item['unitPrice']);
      final total = _money(item['lineTotal']);
      _text(b, 48, y as double, 8, _short(name, 48));
      _text(b, 385, y as double, 8, qty, alignRight: true);
      _text(b, 462, y as double, 8, unit, alignRight: true);
      _text(b, 546, y as double, 8, total, alignRight: true);
      y -= 20;
    }

    if (finalPage) {
      y -= 18;
      _line(b, 340, y + 12, 559, y + 12, '.76 .79 .79');
      _text(b, 380, y - 5, 9, 'Subtotal');
      _text(b, 555, y - 5, 9, _money(order['subtotal']), alignRight: true);
      y -= 18;
      final extra = _number(order['additionalCharges']);
      if (extra > 0) {
        _text(b, 380, y - 5, 9, 'Additional charges');
        _text(b, 555, y - 5, 9, _money(extra), alignRight: true);
        y -= 18;
      }
      _fill(b, .91, .95, .94);
      _rect(b, 340, y - 12, 219, 34);
      _text(
        b,
        352,
        y as double,
        10,
        'TOTAL',
        bold: true,
        color: '.055 .16 .17',
      );
      _text(
        b,
        546,
        y as double,
        12,
        _money(order['grandTotal']),
        alignRight: true,
        bold: true,
        color: '.055 .16 .17',
      );
      y -= 42;
      _text(b, 40, y as double, 8, 'Order status  $status');
      final note = _value(order, 'customerNote', '');
      if (note.isNotEmpty) _text(b, 40, y - 16, 8, 'Note  ${_short(note, 82)}');
    } else {
      _text(b, 40, 120, 8, 'Continued on next page');
    }

    _line(b, 36, 48, 559, 48, '.84 .86 .86');
    _text(
      b,
      40,
      32,
      8,
      'Thank you for your order. This is a computer-generated receipt.',
    );
    _text(b, 555, 32, 8, 'Powered by ScanAura', alignRight: true);
    return b.toString();
  }

  static void _fill(StringBuffer b, double r, double g, double blue) =>
      b.write('$r $g $blue rg\n');

  static void _rect(StringBuffer b, double x, double y, double w, double h) =>
      b.write('$x $y $w $h re f\n');

  static void _line(
    StringBuffer b,
    double x1,
    double y1,
    double x2,
    double y2,
    String color,
  ) => b.write('$color RG 0.7 w $x1 $y1 m $x2 $y2 l S\n');

  static void _text(
    StringBuffer b,
    double x,
    double y,
    int size,
    String value, {
    bool bold = false,
    bool alignRight = false,
    String color = '0.12 0.16 0.17',
  }) {
    final safe = _pdfSafe(value);
    final approximateWidth = safe.length * size * .5;
    final actualX = alignRight ? x - approximateWidth : x;
    b.write(
      'BT /F1 $size Tf $color rg $actualX $y Td (${_escape(safe)}) Tj ET\n',
    );
  }

  static String _pdfSafe(String value) {
    return value
        .replaceAll('₹', 'Rs.')
        .replaceAll('×', 'x')
        .replaceAll('·', '-')
        .replaceAll('→', 'to')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
  }

  static String _escape(String value) => value
      .replaceAll('\\', '\\\\')
      .replaceAll('(', '\\(')
      .replaceAll(')', '\\)');

  static String _value(
    Map<String, dynamic> data,
    String key,
    String fallback,
  ) => data[key]?.toString().trim().isNotEmpty == true
      ? data[key].toString().trim()
      : fallback;

  static double _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;

  static String _money(dynamic value) =>
      'Rs. ${_number(value).toStringAsFixed(2)}';

  static String _pretty(String value) => value
      .toLowerCase()
      .split('_')
      .map(
        (part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' ');

  static String _prettyDate(String value) =>
      value.isEmpty ? '—' : value.replaceFirst('T', ' ').split('.').first;

  static String _short(String value, int max) =>
      value.length <= max ? value : '${value.substring(0, max - 1)}…';
}
