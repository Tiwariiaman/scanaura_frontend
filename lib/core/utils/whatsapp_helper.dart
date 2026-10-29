/// WhatsApp `wa.me` recipient normalization used across ScanAura.
/// Indian local 10-digit numbers are converted to country-code format (91...).
String normalizeWhatsAppRecipient(String rawNumber) {
  var digits = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');

  // Convert an international-call prefix for India, e.g. 0091XXXXXXXXXX.
  if (digits.startsWith('0091') && digits.length == 14) {
    digits = digits.substring(2);
  }

  // Common Indian local formats: 9876543210 or 09876543210.
  if (digits.length == 10) {
    return '91$digits';
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    return '91${digits.substring(1)}';
  }

  // Some forms contain both the country code and domestic trunk prefix.
  if (digits.length == 13 && digits.startsWith('910')) {
    return '91${digits.substring(3)}';
  }

  // Already country-coded Indian number. Do not add a duplicate prefix.
  if (digits.length == 12 && digits.startsWith('91')) {
    return digits;
  }

  // Keep non-Indian international formats unchanged rather than corrupting them.
  return digits;
}
