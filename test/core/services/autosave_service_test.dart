import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_generator/core/services/autosave_service.dart';

void main() {
  test('grava uma única vez 500 ms após a última alteração', () {
    fakeAsync((async) {
      var saves = 0;
      final service = AutosaveService(save: () async => saves++);

      service.markDirty();
      async.elapse(const Duration(milliseconds: 300));
      service.markDirty();
      async.elapse(const Duration(milliseconds: 300));
      service.markDirty();
      async.elapse(const Duration(milliseconds: 499));
      expect(saves, 0);
      expect(service.status, SaveStatus.pending);

      async.elapse(const Duration(milliseconds: 1));
      async.flushMicrotasks();
      expect(saves, 1);
      expect(service.status, SaveStatus.saved);
    });
  });

  test('alterações durante a gravação geram uma nova gravação', () {
    fakeAsync((async) {
      var saves = 0;
      final gate = Completer<void>();
      final service = AutosaveService(
        save: () async {
          saves++;
          if (saves == 1) await gate.future;
        },
      );

      service.markDirty();
      async.elapse(const Duration(milliseconds: 500));
      expect(saves, 1);
      expect(service.status, SaveStatus.saving);

      service.markDirty(); // durante a gravação lenta
      gate.complete();
      async.flushMicrotasks();
      // O debounce da segunda alteração ainda está contando.
      expect(saves, 1);
      expect(service.status, SaveStatus.pending);

      async.elapse(const Duration(milliseconds: 500));
      expect(saves, 2);
      expect(service.status, SaveStatus.saved);
    });
  });

  test('timer que dispara durante uma gravação não é perdido', () {
    fakeAsync((async) {
      var saves = 0;
      final gate = Completer<void>();
      final service = AutosaveService(
        save: () async {
          saves++;
          if (saves == 1) await gate.future;
        },
      );

      service.markDirty();
      async.elapse(const Duration(milliseconds: 500));
      service.markDirty();
      async.elapse(const Duration(milliseconds: 600)); // timer dispara
      expect(saves, 1);

      gate.complete();
      async.flushMicrotasks();
      expect(saves, 2);
      expect(service.status, SaveStatus.saved);
    });
  });

  test('flush grava imediatamente sem esperar o debounce', () {
    fakeAsync((async) {
      var saves = 0;
      final service = AutosaveService(save: () async => saves++);
      service.markDirty();

      var done = false;
      service.flush().then((_) => done = true);
      async.flushMicrotasks();
      expect(saves, 1);
      expect(done, isTrue);

      async.elapse(const Duration(seconds: 1));
      expect(saves, 1, reason: 'o timer cancelado não grava de novo');
    });
  });

  test(
    'erro de gravação vira status error e a próxima alteração tenta de novo',
    () {
      fakeAsync((async) {
        var attempts = 0;
        final statuses = <SaveStatus>[];
        final service = AutosaveService(
          save: () async {
            attempts++;
            if (attempts == 1) throw const FileSystemLikeError();
          },
          onStatusChanged: (s, _) => statuses.add(s),
        );

        service.markDirty();
        async.elapse(const Duration(milliseconds: 500));
        expect(service.status, SaveStatus.error);
        expect(service.lastError, isA<FileSystemLikeError>());

        service.markDirty();
        async.elapse(const Duration(milliseconds: 500));
        expect(service.status, SaveStatus.saved);
        expect(attempts, 2);
        expect(statuses, [
          SaveStatus.pending,
          SaveStatus.saving,
          SaveStatus.error,
          SaveStatus.pending,
          SaveStatus.saving,
          SaveStatus.saved,
        ]);
      });
    },
  );
}

class FileSystemLikeError implements Exception {
  const FileSystemLikeError();
}
