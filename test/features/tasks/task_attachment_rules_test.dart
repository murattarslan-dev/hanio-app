import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/tasks/logic/task_detail_cubit.dart';

void main() {
  group('canDeleteTaskAttachment', () {
    const mine = {'id': 'a1', 'uploaded_by': 'u1'};
    const other = {'id': 'a2', 'uploaded_by': 'u2'};
    const legacy = {'id': 'a3'};

    test('owner her eki silebilir', () {
      for (final a in [mine, other, legacy]) {
        expect(canDeleteTaskAttachment(Map.of(a), userId: 'u1', role: 'owner'),
            isTrue);
      }
    });

    test('digerleri yalniz kendi yukledigini', () {
      expect(canDeleteTaskAttachment(Map.of(mine), userId: 'u1', role: 'rep'),
          isTrue);
      expect(canDeleteTaskAttachment(Map.of(other), userId: 'u1', role: 'rep'),
          isFalse);
    });

    test('yukleyeni bilinmeyen eki owner disinda kimse silemez', () {
      expect(canDeleteTaskAttachment(Map.of(legacy), userId: 'u1', role: 'rep'),
          isFalse);
      expect(canDeleteTaskAttachment(Map.of(legacy), userId: '', role: 'rep'),
          isFalse);
    });
  });
}
