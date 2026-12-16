import '../models/correspondence_models.dart';

/// Synthetic development fixtures only. No departmental file data or RPC.
/// Each number is a base reference, without volume or letter sequence.
List<FileReference> createSimulatedFileReferences() {
  const entries = <(String, String)>[
    ('SIM/UPP/060', '[SIMULASI] Fail induk'),
    ('SIM/UPP/060/100', '[SIMULASI] Pentadbiran'),
    ('SIM/UPP/060/300/1', '[SIMULASI] Mesyuarat'),
    ('SIM/UPP/060/600/1', '[SIMULASI] Pembangunan'),
    ('SIM/UPP/060/601/1-1', '[SIMULASI] Bangunan'),
    ('SIM/UPP/060/602/1', '[SIMULASI] Masjid'),
    ('SIM/UPP/060/606/1', '[SIMULASI] Penyelenggaraan'),
    ('SIM/UPP/060/607/1', '[SIMULASI] Surau'),
  ];
  const timestamp = '2026-12-01T00:00:00Z';
  return List<FileReference>.unmodifiable([
    for (var i = 0; i < entries.length; i++)
      FileReference.fromJson(<String, Object?>{
        'id': '10000000-0000-4000-8000-${(i + 1).toString().padLeft(12, '0')}',
        'file_number': entries[i].$1,
        'title': entries[i].$2,
        'is_active': true,
        'created_at': timestamp,
        'updated_at': timestamp,
        'version': 1,
      }),
  ]);
}
