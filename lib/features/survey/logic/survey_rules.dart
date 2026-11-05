/// Anket kurallari (saf, testli).
library;

import '../../../l10n/l10n.dart';

/// Soru tipleri (API `type`), formdaki sirayla.
const surveyTypes = ['text', 'rating', 'boolean', 'select'];

/// Cevap tipinin etiketi; bilinmeyen tip aynen, bos tip "Metin".
String surveyTypeLabel(AppLocalizations l, String type) => switch (type) {
      'text' || '' => l.surveyTypeText,
      'rating' => l.surveyTypeRating,
      'boolean' => l.surveyTypeBoolean,
      'select' => l.surveyTypeSelect,
      _ => type,
    };

/// Coktan secmeli secenekleri: satir basina bir secenek, bos satirlar atilir.
List<String> surveyOptions(Object? raw) => (raw ?? '')
    .toString()
    .split('\n')
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

/// Zorunlu olup cevaplanmamis sorularin id'leri (soru sirasinda).
List<String> missingRequiredAnswers(
    List<Map<String, dynamic>> questions, Map<String, String?> values) {
  return [
    for (final q in questions)
      if (q['required'] == true &&
          (values[(q['id'] ?? '').toString()] ?? '').trim().isEmpty)
        (q['id'] ?? '').toString(),
  ];
}

/// Soru formu dogrulamasi: coktan secmelide en az iki secenek gerekir.
String? surveyOptionsError(String type, String raw) {
  if (type != 'select') return null;
  final n = surveyOptions(raw).length;
  if (n == 0) return 'Seçenekleri yaz (her satıra bir seçenek)';
  if (n < 2) return 'En az iki seçenek gerekli';
  return null;
}
