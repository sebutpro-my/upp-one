@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/modules/projects/services/project_photo_resizer.dart';

// A plain 3200 x 20 PNG.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAADIAAAAAUCAIAAADAsTAOAAAA+UlEQVR42u3aMQ0AAAgE'
    'sZeCNKQhlZWZuUkV3HypHgAAAAAAAAAAAB4iAQAAAAAAAAAAgAELAAAAAAAAAADAgAUA'
    'AAAAAAAAAGDAAgAAAAAAAAAAMGABAAAAAAAAAABgwAIAAAAAAAAAADBgAQAAAAAAAAAA'
    'GLAAAAAAAAAAAAAMWAAAAAAAAAAAAAYsAAAAAAAAAAAADFgAAAAAAAAAAAAGLAAAAAAA'
    'AAAAAAMWAAAAAAAAAACAAQsAAAAAAAAAAMCABQAAAAAAAAAAgAELAAAAAAAAAADAgAUA'
    'AAAAAAAAAGDAAgAAAAAAAAAAMGABAAAAAAAAAABwLUUsUHh6oG6YAAAAAElFTkSuQmCC';

void main() {
  test('Gambar sebenar dikecilkan kepada JPEG 1600px dalam pelayar', () async {
    final jpeg = await resizeProjectPhoto(base64Decode(_png));
    expect(jpeg.take(2), [0xFF, 0xD8]);
    expect(_size(jpeg), (1600, 10));
  });

  test('Fail yang bukan gambar ditolak', () async {
    await expectLater(resizeProjectPhoto(Uint8List.fromList([1, 2, 3])),
        throwsA(anything));
  });
}

(int, int) _size(Uint8List jpeg) {
  final data = ByteData.sublistView(jpeg);
  var i = 2;
  while (i < jpeg.length) {
    final marker = data.getUint8(i + 1);
    if (marker == 0xC0 || marker == 0xC2) {
      return (data.getUint16(i + 7), data.getUint16(i + 5));
    }
    i += 2 + data.getUint16(i + 2);
  }
  throw StateError('No size found');
}
