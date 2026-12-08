import 'package:mediapipe_core/mediapipe_core.dart';
import 'package:mediapipe_core/platform_interface.dart'
    show CpuThreadProfile, checkCpuNumThreads, defaultCpuNumThreads;
import 'package:test/test.dart';

final class _Options extends TaskOptions {
  _Options({super.cpuNumThreads})
    : super(
        modelPath: 'models/x.task',
        family: 'mediapipe_test',
        registry: const {},
      );
}

void main() {
  // The count the measurements suggest. 0.6.0 sent it by default; since
  // 0.6.1 nothing does (native_structs_test.dart: a task sends 0 for null),
  // and it stays as the count an app can pass for 0.6.0's speed.
  group('defaultCpuNumThreads', () {
    // Processors on the machine -> threads sent for each profile.
    const table = {
      1: (runtime: 0, small: 1, large: 1),
      2: (runtime: 0, small: 1, large: 1),
      3: (runtime: 0, small: 1, large: 1),
      4: (runtime: 0, small: 2, large: 2),
      6: (runtime: 0, small: 2, large: 3),
      8: (runtime: 0, small: 2, large: 4),
      16: (runtime: 0, small: 2, large: 4),
      128: (runtime: 0, small: 2, large: 4),
    };
    for (final MapEntry(key: processors, value: want) in table.entries) {
      test(
        '$processors processors: half of them, at least 1, at most the cap',
        () {
          expect(
            defaultCpuNumThreads(
              CpuThreadProfile.runtime,
              processors: processors,
            ),
            want.runtime,
          );
          expect(
            defaultCpuNumThreads(
              CpuThreadProfile.small,
              processors: processors,
            ),
            want.small,
          );
          expect(
            defaultCpuNumThreads(
              CpuThreadProfile.large,
              processors: processors,
            ),
            want.large,
          );
        },
      );
    }

    test('an app value is passed as is, for every profile', () {
      for (final profile in CpuThreadProfile.values) {
        for (final requested in [0, 1, 3, 64]) {
          expect(
            defaultCpuNumThreads(profile, processors: 8, requested: requested),
            requested,
          );
        }
      }
    });

    test('no processors reported still gives one thread', () {
      expect(defaultCpuNumThreads(CpuThreadProfile.large, processors: 0), 1);
    });

    test('the caps are the measured ones', () {
      expect(CpuThreadProfile.runtime.cap, 0);
      expect(CpuThreadProfile.small.cap, 2);
      expect(CpuThreadProfile.large.cap, 4);
    });
  });

  group('cpuNumThreads', () {
    test('null, zero and positive C ints are accepted', () {
      for (final threads in [null, 0, 1, 4, 0x7fffffff]) {
        expect(() => checkCpuNumThreads(threads), returnsNormally);
        expect(_Options(cpuNumThreads: threads).cpuNumThreads, threads);
      }
    });

    test('negative or too large counts throw when the options are made', () {
      for (final threads in [-1, -8, 0x80000000]) {
        expect(() => checkCpuNumThreads(threads), throwsArgumentError);
        expect(() => _Options(cpuNumThreads: threads), throwsArgumentError);
      }
    });

    test("defaults to null, Google's own default", () {
      expect(_Options().cpuNumThreads, isNull);
    });
  });
}
