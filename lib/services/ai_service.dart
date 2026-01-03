import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/openai/openai_config.dart' as openai;

/// Abstraction for AI tasks: classify from text/metadata and summarize.
abstract class AiService {
  Future<List<DefectTag>> classifyFromText(String text);
  Future<String> summarizeProperty(PropertyModel property);
  Future<FindingAnalysis> analyzeFinding({String text, String? imageAssetPath, Uint8List? imageBytes});
  Future<SearchFilter> parseSearchQuery(String query);
}

/// Simple mock AI service that infers tags by keywords and creates a summary
class MockAiService implements AiService {
  @override
  Future<List<DefectTag>> classifyFromText(String text) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final t = text.toLowerCase();
    final tags = <DefectTag>[];
    if (t.contains('crack')) tags.add(DefectTag.crack);
    if (t.contains('leak') || t.contains('moisture')) tags.addAll([DefectTag.leak, DefectTag.damp]);
    if (t.contains('wire')) tags.add(DefectTag.wiring);
    if (t.contains('finish')) tags.add(DefectTag.finishing);
    if (tags.isEmpty) tags.add(DefectTag.ok);
    return tags;
  }

  @override
  Future<String> summarizeProperty(PropertyModel property) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    int damp = 0, wiring = 0, crack = 0;
    for (final r in property.rooms) {
      for (final f in r.findings) {
        if (f.tags.contains(DefectTag.damp) || f.tags.contains(DefectTag.leak)) damp++;
        if (f.tags.contains(DefectTag.wiring)) wiring++;
        if (f.tags.contains(DefectTag.crack)) crack++;
      }
    }
    final score = property.riskScore;
    final tone = score >= 66
        ? 'High risk'
        : score >= 33
            ? 'Medium risk'
            : 'Low risk';
    return '$tone: damp in $damp findings, exposed wiring in $wiring, cracks in $crack. Overall score ${score.toStringAsFixed(0)}/100.';
  }

  @override
  Future<FindingAnalysis> analyzeFinding({String text = '', String? imageAssetPath, Uint8List? imageBytes}) async {
    final tags = await classifyFromText(text);
    
    // Check if image was provided but no text
    final hasImage = (imageBytes != null && imageBytes.isNotEmpty) || (imageAssetPath != null && imageAssetPath.isNotEmpty);
    final hasText = text.trim().isNotEmpty;
    
    // Heuristic severity from keywords
    final t = text.toLowerCase();
    final sev = t.contains('exposed') || t.contains('wiring') || t.contains('major')
        ? Severity.high
        : (t.contains('leak') || t.contains('damp') || t.contains('crack'))
            ? Severity.medium
            : Severity.low;
    
    // Provide better feedback when image is provided but no analysis is possible
    String title;
    String? notes;
    
    if (hasImage && !hasText) {
      // When image is uploaded but no text, provide a more helpful default
      title = 'Defect detected in image';
      notes = 'Image uploaded for review. Add text description for automated classification, or configure OpenAI for AI-powered image analysis.';
    } else if (hasImage && hasText) {
      // When both image and text are provided, use text-based analysis
      title = tags.contains(DefectTag.crack)
          ? 'Crack observed in image'
          : tags.contains(DefectTag.leak)
              ? 'Possible leak/moisture detected'
              : tags.contains(DefectTag.wiring)
                  ? 'Wiring issue identified'
                  : 'Issue observed in image';
      notes = tags.contains(DefectTag.damp) ? 'Visible damp/discoloration detected.' : 'Review image for details.';
    } else {
      // Text only analysis
      title = tags.contains(DefectTag.crack)
          ? 'Crack observed'
          : tags.contains(DefectTag.leak)
              ? 'Possible leak/moisture'
              : tags.contains(DefectTag.wiring)
                  ? 'Wiring issue'
                  : 'General observation';
      notes = tags.contains(DefectTag.damp) ? 'Visible damp/discoloration.' : null;
    }
    
    return FindingAnalysis(tags: tags.isEmpty ? [DefectTag.ok] : tags, severity: sev, suggestedTitle: title, suggestedNotes: notes);
  }

  @override
  Future<SearchFilter> parseSearchQuery(String query) async {
    // Very simple heuristic parser: extract risk terms and tags
    final q = query.toLowerCase();
    final tags = <DefectTag>{};
    if (q.contains('crack')) tags.add(DefectTag.crack);
    if (q.contains('leak') || q.contains('moisture') || q.contains('damp')) tags.addAll({DefectTag.leak, DefectTag.damp});
    if (q.contains('wire') || q.contains('electrical')) tags.add(DefectTag.wiring);
    if (q.contains('finish')) tags.add(DefectTag.finishing);
    if (q.contains('struct')) tags.add(DefectTag.structural);
    double? minRisk;
    double? maxRisk;
    if (q.contains('high risk')) minRisk = 66;
    if (q.contains('low risk')) maxRisk = 33;
    if (q.contains('medium risk')) {
      minRisk = 33;
      maxRisk = 66;
    }
    // Attempt to capture a city by taking last token after 'in '
    String? city;
    final inIdx = q.indexOf(' in ');
    if (inIdx != -1) {
      city = query.substring(inIdx + 4).trim();
      if (city.isEmpty) city = null;
    }
    return SearchFilter(tags: tags.toList(), minRisk: minRisk, maxRisk: maxRisk, city: city);
  }
}

/// Placeholder for Snowflake connectivity via a backend (e.g., Supabase Edge Function)
/// Do not call Snowflake directly from the client. Instead, expose a secure
/// endpoint that runs AI SQL in Snowflake and returns results. This class
/// defines method signatures for that integration.
class SnowflakeGateway {
  final String? endpoint; // e.g., your Supabase Edge Function URL
  SnowflakeGateway({this.endpoint});

  Future<List<DefectTag>> classifyViaBackend({required String text, String? imageUrl}) async {
    // TODO: Implement HTTP call to your backend which queries Snowflake AI SQL
    debugPrint('SnowflakeGateway.classifyViaBackend called (stub)');
    return MockAiService().classifyFromText(text);
  }

  Future<String> summarizeViaBackend({required PropertyModel property}) async {
    // TODO: Implement HTTP call to your backend which queries Snowflake for summary
    debugPrint('SnowflakeGateway.summarizeViaBackend called (stub)');
    return MockAiService().summarizeProperty(property);
  }
}

/// Smart service that uses OpenAI when configured, else falls back to Mock
class SmartAiService implements AiService {
  final AiService _fallback = MockAiService();

  @override
  Future<List<DefectTag>> classifyFromText(String text) async {
    if (!openai.openAiConfigured) return _fallback.classifyFromText(text);
    try {
      final result = await openai.openAiAnalyzeFinding(text: text);
      final tags = (result['tags'] as List).map((e) => _tagFromString(e.toString())).whereType<DefectTag>().toList();
      return tags.isEmpty ? [DefectTag.ok] : tags;
    } catch (e) {
      debugPrint('OpenAI classifyFromText failed: $e');
      return _fallback.classifyFromText(text);
    }
  }

  @override
  Future<String> summarizeProperty(PropertyModel property) async {
    if (!openai.openAiConfigured) return _fallback.summarizeProperty(property);
    try {
      final text = _propertyToPlainText(property);
      return await openai.openAiSummarize(text);
    } catch (e) {
      debugPrint('OpenAI summarize failed: $e');
      return _fallback.summarizeProperty(property);
    }
  }

  @override
  Future<FindingAnalysis> analyzeFinding({String text = '', String? imageAssetPath, Uint8List? imageBytes}) async {
    if (!openai.openAiConfigured) return _fallback.analyzeFinding(text: text, imageAssetPath: imageAssetPath, imageBytes: imageBytes);
    try {
      Uint8List? bytes = imageBytes;
      if (bytes == null && imageAssetPath != null && imageAssetPath.isNotEmpty) {
        bytes = (await rootBundle.load(imageAssetPath)).buffer.asUint8List();
      }
      final result = await openai.openAiAnalyzeFinding(imageBytes: bytes, text: text);
      final tags = (result['tags'] as List).map((e) => _tagFromString(e.toString())).whereType<DefectTag>().toList();
      final sev = _severityFromString(result['severity']?.toString());
      final sTitle = result['title']?.toString();
      final sNotes = result['notes']?.toString();
      return FindingAnalysis(tags: tags.isEmpty ? [DefectTag.ok] : tags, severity: sev ?? Severity.low, suggestedTitle: sTitle, suggestedNotes: sNotes);
    } catch (e) {
      debugPrint('OpenAI analyzeFinding failed: $e');
      return _fallback.analyzeFinding(text: text, imageAssetPath: imageAssetPath, imageBytes: imageBytes);
    }
  }

   @override
   Future<SearchFilter> parseSearchQuery(String query) async {
     if (!openai.openAiConfigured) return MockAiService().parseSearchQuery(query);
     try {
       final result = await openai.openAiParseSearch(query);
       final tags = (result['tags'] as List?)?.map((e) => _tagFromString(e.toString())).whereType<DefectTag>().toList() ?? const <DefectTag>[];
       final minRisk = (result['risk'] is Map && result['risk']['min'] != null) ? double.tryParse(result['risk']['min'].toString()) : null;
       final maxRisk = (result['risk'] is Map && result['risk']['max'] != null) ? double.tryParse(result['risk']['max'].toString()) : null;
       final city = result['city']?.toString();
       return SearchFilter(tags: tags, minRisk: minRisk, maxRisk: maxRisk, city: city);
     } catch (e) {
       debugPrint('OpenAI parseSearch failed: $e');
       return MockAiService().parseSearchQuery(query);
     }
   }

  String _propertyToPlainText(PropertyModel p) {
    final buf = StringBuffer()
      ..writeln('Property: ${p.name}')
      ..writeln('Address: ${p.address}')
      ..writeln('RiskScore: ${p.riskScore.toStringAsFixed(0)}')
      ..writeln('Rooms:');
    for (final r in p.rooms) {
      buf.writeln(' - ${r.name}:');
      for (final f in r.findings) {
        buf.writeln('   * ${f.title} [${f.severity.name}] tags=${f.tags.map((e) => e.name).join(', ')} notes=${f.notes ?? ''}');
      }
    }
    return buf.toString();
  }
}

DefectTag? _tagFromString(String v) {
  switch (v.toLowerCase()) {
    case 'crack':
      return DefectTag.crack;
    case 'leak':
      return DefectTag.leak;
    case 'damp':
      return DefectTag.damp;
    case 'wiring':
      return DefectTag.wiring;
    case 'finishing':
      return DefectTag.finishing;
    case 'structural':
      return DefectTag.structural;
    case 'ok':
      return DefectTag.ok;
  }
  return null;
}

Severity? _severityFromString(String? v) {
  switch (v?.toLowerCase()) {
    case 'low':
      return Severity.low;
    case 'medium':
      return Severity.medium;
    case 'high':
      return Severity.high;
  }
  return null;
}

class FindingAnalysis {
  final List<DefectTag> tags;
  final Severity severity;
  final String? suggestedTitle;
  final String? suggestedNotes;
  FindingAnalysis({required this.tags, required this.severity, this.suggestedTitle, this.suggestedNotes});
}

class SearchFilter {
  final List<DefectTag> tags;
  final double? minRisk;
  final double? maxRisk;
  final String? city;
  SearchFilter({this.tags = const [], this.minRisk, this.maxRisk, this.city});
}
