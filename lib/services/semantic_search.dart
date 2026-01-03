import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:mapsreimagined/models/property.dart';

/// Represents a semantic search hit within a Finding across all reports
class SearchHit {
  final String propertyId;
  final String roomId;
  final String findingId;
  final double score; // 0..1
  final String title;
  final String propertyName;
  final String roomName;
  final List<DefectTag> tags;
  final String? snippet;
  const SearchHit({
    required this.propertyId,
    required this.roomId,
    required this.findingId,
    required this.score,
    required this.title,
    required this.propertyName,
    required this.roomName,
    required this.tags,
    this.snippet,
  });
}

/// Lightweight TF-IDF based semantic search with synonym expansion and tag/room boosts.
class SemanticSearch {
  final Map<String, List<String>> _synonyms = const {
    'electrical': ['wire', 'wiring', 'cable', 'socket', 'outlet'],
    'leak': ['leaks', 'leaking', 'moisture', 'damp', 'water stain', 'seepage'],
    'crack': ['cracks', 'cracked', 'fracture', 'hairline'],
    'mold': ['mould', 'fungus', 'mildew'],
    'finish': ['finishing', 'paint', 'plaster', 'tile', 'sealant', 'caulk'],
    'structure': ['structural', 'beam', 'column', 'foundation'],
    'rust': ['corrosion', 'oxidation'],
  };

  List<SearchHit> search(String rawQuery, List<PropertyModel> data) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return const [];

    // Tokenize helper
    List<String> tok(String s) {
      final base = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
      // add bigrams for phrase awareness
      final bigrams = <String>[];
      for (var i = 0; i < base.length - 1; i++) {
        bigrams.add('${base[i]}_${base[i + 1]}');
      }
      return [...base, ...bigrams];
    }

    // Expand query with synonyms
    final qTokens = tok(query);
    final expanded = <String>{...qTokens};
    for (final t in qTokens) {
      for (final entry in _synonyms.entries) {
        if (t.contains(entry.key)) expanded.addAll(entry.value);
      }
    }
    final queryTokens = expanded.toList();

    // Build corpus documents = each finding
    final docs = <_Doc>[];
    for (final p in data) {
      for (final r in p.rooms) {
        for (final f in r.findings) {
          final fieldText = [
            p.name,
            p.address,
            r.name,
            f.title,
            f.notes ?? '',
            f.tags.map((e) => e.name).join(' '),
          ].join(' ');
          final tokens = tok(fieldText);
          docs.add(_Doc(
            propertyId: p.id,
            roomId: r.id,
            findingId: f.id,
            tokens: tokens,
            title: f.title,
            propertyName: p.name,
            roomName: r.name,
            tags: f.tags,
            notes: f.notes,
          ));
        }
      }
    }
    if (docs.isEmpty) return const [];

    // IDF computation
    final df = <String, int>{};
    for (final d in docs) {
      for (final t in d.tokens.toSet()) {
        df[t] = (df[t] ?? 0) + 1;
      }
    }
    final totalDocs = docs.length.toDouble();
    final idf = <String, double>{};
    for (final e in df.entries) {
      idf[e.key] = math.log((totalDocs + 1) / (e.value + 1)) + 1.0; // smoothed idf
    }

    // Vectorize docs with boosts: title x1.6, tags x1.8, room x1.3, property x1.1
    for (final d in docs) {
      final tf = <String, double>{};
      for (final t in d.tokens) {
        tf[t] = (tf[t] ?? 0) + 1;
      }
      final vec = <String, double>{};
      tf.forEach((t, f) {
        final w = (idf[t] ?? 1.0) * (1 + math.log(f));
        vec[t] = w;
      });
      // Light boosts by adding extra weighted tokens
      void boost(String text, double b) {
        for (final t in tok(text)) {
          vec[t] = (vec[t] ?? 0) + (idf[t] ?? 1.0) * b;
        }
      }
      boost(d.title, 0.6);
      boost(d.tags.map((e) => e.name).join(' '), 0.8);
      boost(d.roomName, 0.3);
      boost(d.propertyName, 0.1);
      d.vector = vec;
    }

    // Query vector
    final qtf = <String, double>{};
    for (final t in queryTokens) {
      qtf[t] = (qtf[t] ?? 0) + 1;
    }
    final qvec = <String, double>{};
    qtf.forEach((t, f) {
      qvec[t] = (idf[t] ?? 1.0) * (1 + math.log(f));
    });

    double norm(Map<String, double> v) => math.sqrt(v.values.fold<double>(0, (s, x) => s + x * x));
    final qn = norm(qvec);
    if (qn == 0) return const [];

    double dot(Map<String, double> a, Map<String, double> b) {
      double s = 0;
      if (a.length < b.length) {
        for (final e in a.entries) {
          final bv = b[e.key];
          if (bv != null) s += e.value * bv;
        }
      } else {
        for (final e in b.entries) {
          final av = a[e.key];
          if (av != null) s += e.value * av;
        }
      }
      return s;
    }

    final hits = <SearchHit>[];
    for (final d in docs) {
      final dn = norm(d.vector);
      if (dn == 0) continue;
      var score = dot(qvec, d.vector) / (qn * dn);
      // Extra boost if any tag name explicitly appears in query
      for (final t in d.tags) {
        if (query.contains(t.name)) score += 0.05;
      }
      // Clip to 0..1
      score = score.clamp(0.0, 1.0);
      if (score > 0.02) {
        hits.add(SearchHit(
          propertyId: d.propertyId,
          roomId: d.roomId,
          findingId: d.findingId,
          score: score,
          title: d.title,
          propertyName: d.propertyName,
          roomName: d.roomName,
          tags: d.tags,
          snippet: d.notes,
        ));
      }
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(100).toList();
  }
}

class _Doc {
  final String propertyId;
  final String roomId;
  final String findingId;
  final List<String> tokens;
  final String title;
  final String propertyName;
  final String roomName;
  final List<DefectTag> tags;
  final String? notes;
  Map<String, double> vector = const {};
  _Doc({
    required this.propertyId,
    required this.roomId,
    required this.findingId,
    required this.tokens,
    required this.title,
    required this.propertyName,
    required this.roomName,
    required this.tags,
    required this.notes,
  });
}
