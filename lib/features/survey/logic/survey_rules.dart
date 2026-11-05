/// Anket kurallari (saf, testli).
library;

/// Soru tipleri (API `type`) -> Turkce etiket.
const surveyTypeLabels = {
  'text': 'Metin',
  'rating': 'Puan (1-5)',
  'boolean': 'Evet / Hayır',
  'select': 'Çoktan seçmeli',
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
