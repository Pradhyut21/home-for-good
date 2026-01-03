import 'package:mapsreimagined/models/property.dart';

/// In-memory sample dataset to simulate properties, rooms, findings, and media
class SampleData {
  static List<PropertyModel> load() {
    final p1Rooms = [
      RoomModel(
        id: 'r1',
        name: 'Living Room',
        findings: [
          FindingModel(
            id: 'f1',
            title: 'Hairline crack above window lintel',
            notes: 'Possible settling; monitor over time',
            tags: const [DefectTag.crack, DefectTag.structural],
            severity: Severity.medium,
            media: const [
              MediaItem(id: 'm1', path: 'assets/icons/dreamflow_icon.jpg', type: 'image', metadata: {'label': 'crack'}),
            ],
          ),
        ],
      ),
      RoomModel(
        id: 'r2',
        name: 'Kitchen',
        findings: [
          FindingModel(
            id: 'f2',
            title: 'Exposed wiring near countertop',
            notes: 'Urgent: add cover plate and test circuit',
            tags: const [DefectTag.wiring],
            severity: Severity.high,
            media: const [
              MediaItem(id: 'm2', path: 'assets/icons/dreamflow_icon.jpg', type: 'image', metadata: {'label': 'wiring'}),
            ],
          ),
          FindingModel(
            id: 'f3',
            title: 'Moisture under sink cabinet',
            notes: 'Likely slow leak from trap',
            tags: const [DefectTag.leak, DefectTag.damp],
            severity: Severity.medium,
            media: const [
              MediaItem(id: 'm3', path: 'assets/icons/dreamflow_icon.jpg', type: 'image', metadata: {'label': 'leak'}),
            ],
          ),
        ],
      ),
      RoomModel(
        id: 'r3',
        name: 'Bedroom 1',
        findings: [
          FindingModel(
            id: 'f4',
            title: 'Good condition',
            notes: 'No issues observed',
            tags: const [DefectTag.ok],
            severity: Severity.low,
            media: const [],
          ),
        ],
      ),
    ];

    final p2Rooms = [
      RoomModel(
        id: 'r4',
        name: 'Bathroom',
        findings: [
          FindingModel(
            id: 'f5',
            title: 'Visible damp on ceiling',
            notes: 'Ventilation inadequate; test fan',
            tags: const [DefectTag.damp],
            severity: Severity.high,
            media: const [MediaItem(id: 'm4', path: 'assets/icons/dreamflow_icon.jpg', type: 'image', metadata: {'label': 'damp'})],
          ),
        ],
      ),
      RoomModel(
        id: 'r5',
        name: 'Hallway',
        findings: [
          FindingModel(
            id: 'f6',
            title: 'Poor finishing on skirting',
            notes: 'Gaps present; needs reseal',
            tags: const [DefectTag.finishing],
            severity: Severity.low,
            media: const [],
          ),
        ],
      ),
    ];

    return [
      PropertyModel(
        id: 'p1',
        name: 'Sunrise Apartments 12A',
        address: '12A, Elm Street, NY',
        lat: 40.758,
        lng: -73.9855,
        image: 'assets/images/modern_apartment_exterior_city_skyline_blue_1767349677641.jpg',
        rooms: p1Rooms,
        riskScore: _score(p1Rooms),
        lastUpdated: DateTime.now().subtract(const Duration(hours: 6)),
      ),
      PropertyModel(
        id: 'p2',
        name: 'Riverside Towers 5F',
        address: '5F, Riverside Ave, NJ',
        lat: 40.7357,
        lng: -74.1724,
        image: 'assets/images/apartment_living_room_interior_bright_white_1767349678545.jpg',
        rooms: p2Rooms,
        riskScore: _score(p2Rooms),
        lastUpdated: DateTime.now().subtract(const Duration(days: 1, hours: 3)),
      ),
    ];
  }

  static double _score(List<RoomModel> rooms) {
    // Simple risk model: high=3, medium=2, low=1; normalize to 0-100
    int points = 0;
    int findings = 0;
    for (final r in rooms) {
      for (final f in r.findings) {
        findings++;
        points += switch (f.severity) { Severity.high => 3, Severity.medium => 2, Severity.low => 1 };
      }
    }
    if (findings == 0) return 0;
    final maxPoints = findings * 3;
    return (points / maxPoints) * 100;
  }
}
