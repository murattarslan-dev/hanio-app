import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/products/logic/category_suggestions.dart';

void main() {
  const cats = [
    'Abutment',
    'İmplant',
    'Isı Cihazı',
    'Kemik Grefti',
    'Membran',
    'abutment ',
    'Vida',
  ];

  group('categorySuggestions', () {
    test('bos sorgu: tum kategoriler, tekrarlar tek', () {
      expect(categorySuggestions(cats, ''), [
        'Abutment',
        'İmplant',
        'Isı Cihazı',
        'Kemik Grefti',
        'Membran',
        'Vida',
      ]);
    });

    test('ilk harfler: baslayanlar once, icerenler sonra', () {
      expect(categorySuggestions(cats, 'me'), ['Membran', 'Abutment']);
      expect(categorySuggestions(cats, 'em'), ['Kemik Grefti', 'Membran']);
    });

    test('buyuk/kucuk harf ve Turkce I/İ duyarsiz', () {
      expect(categorySuggestions(cats, 'ab'), ['Abutment']);
      expect(categorySuggestions(cats, 'AB'), ['Abutment']);
      expect(categorySuggestions(cats, 'imp'), ['İmplant']);
      expect(categorySuggestions(cats, 'İMP'), ['İmplant']);
      expect(categorySuggestions(cats, 'ısı'), ['Isı Cihazı']);
      expect(categorySuggestions(cats, 'ISI'), ['Isı Cihazı']);
    });

    test('eslesme yoksa bos', () {
      expect(categorySuggestions(cats, 'xyz'), isEmpty);
    });

    test('limit uygulanir', () {
      expect(categorySuggestions(cats, '', limit: 2), ['Abutment', 'İmplant']);
    });

    test('bos ve bosluk kategoriler atlanir', () {
      expect(categorySuggestions(['', '  ', 'Vida'], 'v'), ['Vida']);
    });
  });

  group('matchingCategory', () {
    test('birebir ayni yazim (harf duyarsiz, kirpilmis) donulur', () {
      expect(matchingCategory(cats, 'abutment'), 'Abutment');
      expect(matchingCategory(cats, ' VİDA '), 'Vida');
      expect(matchingCategory(cats, 'implant'), 'İmplant');
    });

    test('kismi yazim eslesmez', () {
      expect(matchingCategory(cats, 'abut'), isNull);
      expect(matchingCategory(cats, ''), isNull);
    });
  });

  test('foldTr', () {
    expect(foldTr('IŞIK'), 'ışık');
    expect(foldTr('İZMİR'), 'izmir');
    expect(foldTr(' Abc '), 'abc');
  });
}
