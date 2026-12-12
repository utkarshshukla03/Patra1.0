import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Logs every backend call (Firestore, Firebase Auth, ML HTTP API,
/// Cloud Functions, Cloudinary): what was sent, who called it, how long it
/// took, and what came back.
///
/// Active only in debug builds (or when [enabled] is set to true), so
/// nothing is printed in release. Every line starts with `[API]`, so you can
/// filter the `flutter run` terminal output with `grep "\[API\]"`.
class ApiLogger {
  ApiLogger._();

  /// Turn logging on/off at runtime. Defaults to debug builds only.
  static bool enabled = kDebugMode;

  /// Request/response bodies longer than this are cut off in the log.
  static int maxBodyLength = 2000;

  static int _nextId = 1;

  /// Runs [action] and logs its start, result (via [describeResult]) or
  /// error, and duration. The result/error is passed through unchanged.
  static Future<T> track<T>(
    String service,
    String operation,
    Future<T> Function() action, {
    Object? request,
    Object? Function(T result)? describeResult,
  }) async {
    if (!enabled) return action();

    final tag = '#${_nextId++} $service › $operation';
    final caller = _caller();
    write('→ $tag${caller != null ? '  ($caller)' : ''}'
        '${request != null ? '\n   request: ${format(request)}' : ''}');

    final watch = Stopwatch()..start();
    try {
      final result = await action();
      watch.stop();
      final described =
          describeResult != null ? describeResult(result) : result;
      write('✓ $tag (${watch.elapsedMilliseconds} ms)'
          '${described != null ? '\n   response: ${format(described)}' : ''}');
      return result;
    } catch (e) {
      watch.stop();
      write('✗ $tag (${watch.elapsedMilliseconds} ms)\n   error: $e');
      rethrow;
    }
  }

  /// Logs a realtime listener: when it starts, every update it delivers
  /// (via [describeEvent]), errors, and when it is cancelled.
  static Stream<T> trackStream<T>(
    String service,
    String operation,
    Stream<T> stream, {
    Object? Function(T event)? describeEvent,
  }) {
    if (!enabled) return stream;

    final tag = '#${_nextId++} $service › $operation';
    final caller = _caller();
    var updates = 0;
    final watch = Stopwatch();

    return Stream<T>.multi((controller) {
      watch.start();
      write('⇢ $tag listening${caller != null ? '  ($caller)' : ''}');
      final sub = stream.listen(
        (event) {
          updates++;
          final described =
              describeEvent != null ? describeEvent(event) : event;
          write('⇠ $tag update #$updates (${watch.elapsedMilliseconds} ms)'
              '${described != null ? '\n   response: ${format(described)}' : ''}');
          controller.add(event);
        },
        onError: (Object e, StackTrace st) {
          write('✗ $tag listener error\n   error: $e');
          controller.addError(e, st);
        },
        onDone: controller.close,
      );
      controller
        ..onPause = sub.pause
        ..onResume = sub.resume
        ..onCancel = () {
          write('⇥ $tag stopped listening after $updates update(s)');
          return sub.cancel();
        };
    }, isBroadcast: stream.isBroadcast);
  }

  /// Prints one `[API]` line (or block) to the console.
  static void write(String message) {
    // debugPrint throttles long output so it isn't dropped on Android.
    debugPrint('[API] $message');
  }

  /// Pretty-prints [value] (JSON when possible) and cuts it to
  /// [maxBodyLength].
  static String format(Object? value) {
    String text;
    if (value is String) {
      // Pretty-print JSON bodies when possible.
      try {
        text = const JsonEncoder.withIndent('  ').convert(jsonDecode(value));
      } catch (_) {
        text = value;
      }
    } else if (value is _HttpResult) {
      return 'status ${value.status}\n   ${format(value.body)}';
    } else {
      try {
        text = JsonEncoder.withIndent('  ', (o) => o.toString()).convert(value);
      } catch (_) {
        text = value.toString();
      }
    }
    if (text.length > maxBodyLength) {
      text = '${text.substring(0, maxBodyLength)}… (${text.length} chars)';
    }
    return text.replaceAll('\n', '\n   ');
  }

  /// The first app frame outside the logging code, e.g.
  /// `services/like_service.dart:128`. Best effort; null if not found.
  static String? _caller() {
    final lines = StackTrace.current.toString().split('\n');
    for (final line in lines) {
      if (line.contains('api_logger.dart') ||
          line.contains('firestore_logger.dart') ||
          !line.contains('lib/')) {
        continue;
      }
      final match = RegExp(r'lib/([\w/]+\.dart)[ :](\d+)').firstMatch(line);
      if (match != null) return '${match.group(1)}:${match.group(2)}';
    }
    return null;
  }
}

/// An [http.Client] that logs each request and its full response.
/// Use it instead of the top-level `http.get` / `http.post` functions.
class LoggingHttpClient extends http.BaseClient {
  LoggingHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!ApiLogger.enabled) return _inner.send(request);

    final body = request is http.Request && request.body.isNotEmpty
        ? request.body
        : null;

    late List<int> bytes;
    final streamed = await ApiLogger.track<http.StreamedResponse>(
      'HTTP',
      '${request.method} ${request.url}',
      () async {
        final response = await _inner.send(request);
        bytes = await response.stream.toBytes();
        return response;
      },
      request: body,
      describeResult: (r) =>
          _HttpResult(r.statusCode, utf8.decode(bytes, allowMalformed: true)),
    );

    // The body stream was consumed for logging; hand back a fresh copy.
    return http.StreamedResponse(
      Stream.value(bytes),
      streamed.statusCode,
      contentLength: bytes.length,
      request: streamed.request,
      headers: streamed.headers,
      isRedirect: streamed.isRedirect,
      persistentConnection: streamed.persistentConnection,
      reasonPhrase: streamed.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}

class _HttpResult {
  const _HttpResult(this.status, this.body);
  final int status;
  final String body;
}
