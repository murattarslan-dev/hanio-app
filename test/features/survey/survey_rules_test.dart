import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/survey/logic/survey_rules.dart';

void main() {
  test('surveyOptions: bos satirlar atilir', () {
    expect(surveyOptions(' A \n\nB\n  '), ['A', 'B']);
    expect(surveyOptions(null), isEmpty);
  });

  test('missingRequiredAnswers: yalniz zorunlu ve bos olanlar', () {
    final qs = [
      {'id': '1', 'required': true},
      {'id': '2', 'required': false},
      {'id': '3', 'required': true},
      {'id': '4', 'required': true},
    ];
    expect(missingRequiredAnswers(qs, {'1': 'x', '3': '  ', '2': null}),
        ['3', '4']);
  });

  test('surveyOptionsError: coktan secmelide en az iki secenek', () {
    expect(surveyOptionsError('text', ''), isNull);
    expect(surveyOptionsError('select', ''), isNotNull);
    expect(surveyOptionsError('select', 'Tek'), 'En az iki seçenek gerekli');
    expect(surveyOptionsError('select', 'A\nB'), isNull);
  });
}
