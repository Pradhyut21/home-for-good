// OpenAI configuration per AI spec. Values resolved at runtime via env vars.
// All OpenAI-related client code lives in this file.

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

const apiKey = String.fromEnvironment('OPENAI_PROXY_API_KEY');
const endpoint = String.fromEnvironment('OPENAI_PROXY_ENDPOINT');

bool get openAiConfigured => apiKey.isNotEmpty && endpoint.isNotEmpty;

Future<Map<String, dynamic>> _postChat(Map<String, dynamic> body) async {
  final uri = Uri.parse(endpoint);
  final res = await http.post(
    uri,
    headers: {
      'Authorization': 'Bearer $apiKey',
      'Content-Type': 'application/json',
    },
    body: jsonEncode(body),
  );
  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw Exception('OpenAI error ${res.statusCode}: ${res.body}');
  }
  return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
}

/// Summarize the property description and stats into a friendly paragraph.
Future<String> openAiSummarize(String plainText) async {
  final sys = 'You are a concise building inspection assistant. Output 2-3 sentences.';
  final body = {
    'model': 'gpt-4o',
    'messages': [
      {'role': 'system', 'content': sys},
      {'role': 'user', 'content': plainText},
    ],
  };
  final resp = await _postChat(body);
  final content = (((resp['choices'] as List).first)['message']['content']) as String?;
  return content ?? 'Summary unavailable.';
}

/// Analyze finding from optional image and text. Forces JSON output.
/// Returns: { tags: List<String>, severity: String, title?: String, notes?: String }
Future<Map<String, dynamic>> openAiAnalyzeFinding({Uint8List? imageBytes, String text = ''}) async {
  const sys = 'You are a building defect classifier. Output a JSON object. Keys: tags (array, choose from [crack, leak, damp, wiring, finishing, structural, ok], at least one), severity (one of low, medium, high), title (short 3-6 words), and notes (one concise sentence). Respond ONLY with a JSON object.';
  final userContent = <Map<String, dynamic>>[];
  if (text.trim().isNotEmpty) {
    userContent.add({'type': 'text', 'text': text});
  }
  if (imageBytes != null) {
    final b64 = base64Encode(imageBytes);
    userContent.add({
      'type': 'image_url',
      'image_url': {'url': 'data:image/jpeg;base64,$b64'},
    });
  }
  final body = {
    'model': 'gpt-4o',
    'response_format': {'type': 'json_object'},
    'messages': [
      {'role': 'system', 'content': sys},
      {'role': 'user', 'content': userContent},
    ],
  };
  final resp = await _postChat(body);
  final content = (((resp['choices'] as List).first)['message']['content']) as String?;
  if (content == null) return {'tags': ['ok'], 'severity': 'low'};
  try {
    final parsed = jsonDecode(content) as Map<String, dynamic>;
    final tags = (parsed['tags'] as List?)?.map((e) => e.toString()).toList() ?? ['ok'];
    final severity = (parsed['severity']?.toString() ?? 'low');
    final title = parsed['title']?.toString();
    final notes = parsed['notes']?.toString();
    return {'tags': tags, 'severity': severity, 'title': title, 'notes': notes};
  } catch (_) {
    return {'tags': ['ok'], 'severity': 'low'};
  }
}

/// Parse a natural language search query into structured filters
/// Returns: { tags: List<String>, risk: {min: number?, max: number?}, city: String? }
Future<Map<String, dynamic>> openAiParseSearch(String query) async {
  const sys = 'You turn building-inspection search queries into filters. Output a JSON object with keys: tags (array of zero or more from [crack, leak, damp, wiring, finishing, structural, ok]), risk (object with optional min and max values in 0-100), city (string or null). Respond ONLY with a JSON object.';
  final body = {
    'model': 'gpt-4o-mini',
    'response_format': {'type': 'json_object'},
    'messages': [
      {'role': 'system', 'content': sys},
      {'role': 'user', 'content': query},
    ],
  };
  final resp = await _postChat(body);
  final content = (((resp['choices'] as List).first)['message']['content']) as String?;
  if (content == null) return {'tags': <String>[], 'risk': {}, 'city': null};
  try {
    final parsed = jsonDecode(content) as Map<String, dynamic>;
    return parsed;
  } catch (_) {
    return {'tags': <String>[], 'risk': {}, 'city': null};
  }
}
