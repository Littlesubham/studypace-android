import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/study_models.dart';

class AiDetectionResult {
  AiDetectionResult({
    required this.bookTitle,
    required this.category,
    required this.chapters,
  });

  final String bookTitle;
  final StudyCategory category;
  final List<Chapter> chapters;
}

class MissingApiKeyException implements Exception {
  const MissingApiKeyException();
}

const String _endpoint = 'https://generativelanguage.googleapis.com/v1beta/interactions';
const String _model = 'gemini-helium';
const String _compiledKey = String.fromEnvironment('GEMINI_API_KEY');

const Map<String, dynamic> _responseSchema = {
  'type': 'object',
  'properties': {
    'bookTitle': {
      'type': 'string',
      'description': 'Short title of the book or subject detected from the Table of Contents.',
    },
    'category': {
      'type': 'string',
      'enum': ['history', 'geography', 'science', 'math', 'cs', 'literature', 'polity', 'general'],
    },
    'chapters': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'title': {'type': 'string'},
          'startPage': {'type': 'integer'},
          'endPage': {'type': 'integer'},
        },
        'required': ['title', 'startPage', 'endPage'],
      },
    },
  },
  'required': ['bookTitle', 'category', 'chapters'],
};

String _extractJsonText(Map<String, dynamic> data) {
  final outText = data['output_text'];
  if (outText is String && outText.trim().isNotEmpty) return outText;

  final steps = data['steps'];
  if (steps is List) {
    for (var i = steps.length - 1; i >= 0; i--) {
      final step = steps[i];
      if (step is Map && step['type'] == 'model_output' && step['content'] is List) {
        final buf = StringBuffer();
        for (final item in step['content'] as List) {
          if (item is Map && item['type'] == 'text' && item['text'] is String) {
            buf.write(item['text'] as String);
          }
        }
        if (buf.toString().trim().isNotEmpty) return buf.toString();
      }
    }
  }
  return '';
}

Future<AiDetectionResult> detectChaptersWithGemini({
  required Uint8List bytes,
  required String mimeType,
  required String userApiKey,
}) async {
  final key = userApiKey.trim().isNotEmpty ? userApiKey.trim() : _compiledKey;
  if (key.isEmpty) {
    throw const MissingApiKeyException();
  }

  final isPdf = mimeType == 'application/pdf';
  final mediaBlock = <String, dynamic>{
    'type': isPdf ? 'document' : 'image',
    'data': base64Encode(bytes),
    'mime_type': mimeType,
  };

  final body = jsonEncode({
    'model': _model,
    'store': false,
    'input': [
      mediaBlock,
      {
        'type': 'text',
        'text':
            'Read this Table of Contents / syllabus (Bengali, English, or mixed). Extract every chapter/unit with its exact startPage and endPage in English digits (0-9). If only start pages appear, set each endPage to (next startPage - 1) and estimate +20 pages for the last chapter. Ignore headers like Contents or সূচিপত্র. Identify bookTitle and subject category.',
      },
    ],
    'response_format': {
      'type': 'text',
      'mime_type': 'application/json',
      'schema': _responseSchema,
    },
  });

  final resp = await http
      .post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': key,
          'Api-Revision': '2026-05-20',
        },
        body: body,
      )
      .timeout(const Duration(seconds: 45));

  if (resp.statusCode < 200 || resp.statusCode >= 300) {
    throw Exception('Gemini API error (${resp.statusCode})');
  }

  final payload = jsonDecode(resp.body) as Map<String, dynamic>;
  final jsonStr = _extractJsonText(payload);
  if (jsonStr.isEmpty) {
    throw Exception('Empty AI response');
  }

  final parsed = jsonDecode(jsonStr) as Map<String, dynamic>;
  final rawChapters = (parsed['chapters'] as List<dynamic>?) ?? const [];
  final ts = DateTime.now().millisecondsSinceEpoch;
  final chapters = <Chapter>[];

  for (var i = 0; i < rawChapters.length; i++) {
    final item = rawChapters[i];
    if (item is! Map) continue;
    final title = (item['title']?.toString() ?? '').trim();
    if (title.isEmpty) continue;
    final sp = ((item['startPage'] as num?)?.round() ?? 1).clamp(1, 5000);
    final ep = ((item['endPage'] as num?)?.round() ?? sp).clamp(sp, 5000);
    chapters.add(Chapter(id: 'ai_${ts}_$i', title: title, startPage: sp, endPage: ep));
  }

  for (var i = 0; i < chapters.length - 1; i++) {
    if (chapters[i].endPage == chapters[i].startPage && chapters[i + 1].startPage > chapters[i].startPage) {
      chapters[i].endPage = chapters[i + 1].startPage - 1;
    }
  }

  return AiDetectionResult(
    bookTitle: (parsed['bookTitle']?.toString() ?? '').trim(),
    category: StudyCategory.fromId(parsed['category']?.toString()),
    chapters: chapters,
  );
}
