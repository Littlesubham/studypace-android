import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/study_models.dart';

class AiDetectionResult {
  AiDetectionResult({
    required this.bookTitle,
    required this.category,
    required this.chapters,
    required this.modelUsed,
  });

  final String bookTitle;
  final StudyCategory category;
  final List<Chapter> chapters;
  final String modelUsed;
}

class MissingApiKeyException implements Exception {
  const MissingApiKeyException();
}

class GeminiApiException implements Exception {
  const GeminiApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

const String _endpoint = 'https://generativelanguage.googleapis.com/v1beta/interactions';
const List<String> _models = ['gemini-helium', 'gemini-3.5-flash-lite', 'gemini-4-hydrogen'];
const String _compiledKey = String.fromEnvironment('GEMINI_API_KEY');

const Map<String, dynamic> _responseSchema = {
  'type': 'object',
  'properties': {
    'bookTitle': {'type': 'string'},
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

String detectMimeFromBytes(Uint8List bytes, String fallback) {
  if (bytes.length < 4) return fallback;
  if (bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46) return 'application/pdf';
  if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return 'image/png';
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'image/jpeg';
  if (bytes.length >= 12 &&
      ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
      ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
    return 'image/webp';
  }
  return fallback;
}

String _cleanApiKey(String raw) => raw.replaceAll(RegExp(r'[\s\x22\x27]'), '');

String _extractErrorMessage(String body, int status) {
  try {
    final decoded = jsonDecode(body);
    final errObj = decoded is List && decoded.isNotEmpty
        ? (decoded.first is Map ? decoded.first['error'] : null)
        : (decoded is Map ? decoded['error'] : null);
    if (errObj is Map && errObj['message'] is String) {
      return errObj['message'] as String;
    }
  } catch (_) {}
  final trimmed = body.trim();
  return trimmed.isNotEmpty ? trimmed.substring(0, trimmed.length > 220 ? 220 : trimmed.length) : 'HTTP $status';
}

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

Map<String, dynamic> _parseJsonFlexible(String raw) {
  var cleaned = raw.trim();
  cleaned = cleaned.replaceFirst(RegExp(r'^```json\s*', caseSensitive: false), '');
  cleaned = cleaned.replaceFirst(RegExp(r'^```\s*'), '');
  cleaned = cleaned.replaceFirst(RegExp(r'```\s*$'), '').trim();
  final start = cleaned.indexOf('{');
  final end = cleaned.lastIndexOf('}');
  if (start >= 0 && end > start) {
    cleaned = cleaned.substring(start, end + 1);
  }
  return jsonDecode(cleaned) as Map<String, dynamic>;
}

Future<AiDetectionResult> detectChaptersWithGemini({
  required Uint8List bytes,
  required String mimeType,
  required String userApiKey,
}) async {
  final key = _cleanApiKey(userApiKey.isNotEmpty ? userApiKey : _compiledKey);
  if (key.isEmpty) throw const MissingApiKeyException();

  final realMime = detectMimeFromBytes(bytes, mimeType);
  final mediaBlock = <String, dynamic>{
    'type': realMime == 'application/pdf' ? 'document' : 'image',
    'data': base64Encode(bytes),
    'mime_type': realMime,
  };

  const prompt = 'Read this Table of Contents / syllabus (Bengali, English, or mixed). '
      'Return ONLY a valid JSON object with keys: "bookTitle" (string), '
      '"category" (one of history, geography, science, math, cs, literature, polity, general), '
      'and "chapters" (array of { "title": string, "startPage": integer, "endPage": integer }). '
      'Convert Bengali digits (০-৯) to standard digits (0-9). '
      'If only start pages appear, set each endPage to (next startPage - 1), and +20 pages for the last chapter. '
      'Ignore headings like Contents or সূচিপত্র.';

  GeminiApiException? lastError;

  for (final model in _models) {
    for (final useSchema in [true, false]) {
      try {
        final payloadMap = <String, dynamic>{
          'model': model,
          'store': false,
          'input': [
            mediaBlock,
            {'type': 'text', 'text': prompt},
          ],
        };
        if (useSchema) {
          payloadMap['response_format'] = {
            'type': 'text',
            'mime_type': 'application/json',
            'schema': _responseSchema,
          };
        }

        final resp = await http
            .post(
              Uri.parse(_endpoint),
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': key,
                'Api-Revision': '2026-05-20',
              },
              body: jsonEncode(payloadMap),
            )
            .timeout(const Duration(seconds: 45));

        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          final msg = _extractErrorMessage(resp.body, resp.statusCode);
          lastError = GeminiApiException('Gemini ($model · ${resp.statusCode}): $msg', statusCode: resp.statusCode);
          final low = msg.toLowerCase();
          if (resp.statusCode == 401 || resp.statusCode == 403 || low.contains('api key not valid') || low.contains('api_key_invalid')) {
            throw lastError;
          }
          if (useSchema && resp.statusCode == 400) continue;
          break;
        }

        final payload = jsonDecode(resp.body) as Map<String, dynamic>;
        final jsonStr = _extractJsonText(payload);
        if (jsonStr.isEmpty) {
          lastError = const GeminiApiException('Gemini returned an empty response.');
          continue;
        }

        final parsed = _parseJsonFlexible(jsonStr);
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
          modelUsed: model,
        );
      } on GeminiApiException {
        rethrow;
      } catch (e) {
        lastError = GeminiApiException('Connection/parse error ($model): $e');
        if (!useSchema) break;
      }
    }
  }

  throw lastError ?? const GeminiApiException('Gemini API request failed.');
}
