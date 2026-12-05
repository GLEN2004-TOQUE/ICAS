import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Turns the address that works in Chrome into the camera feed.
///
/// `http://192.168.18.170:5001/` is the website. The pictures are at
/// `/video_feed` on that same server.
Uri? yoloFeedUri(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.path.isEmpty || uri.path == '/') {
    return uri.replace(path: '/video_feed');
  }
  return uri;
}

/// Pulls JPEG frames out of an MJPEG byte stream.
class JpegFrameBuffer {
  final List<int> _bytes = <int>[];

  List<Uint8List> add(List<int> chunk) {
    _bytes.addAll(chunk);
    final frames = <Uint8List>[];
    while (true) {
      final start = _marker(_bytes, 0xD8);
      if (start < 0) {
        if (_bytes.length > 1) {
          final last = _bytes.last;
          _bytes
            ..clear()
            ..add(last);
        }
        break;
      }
      if (start > 0) _bytes.removeRange(0, start);
      final end = _marker(_bytes, 0xD9, 2);
      if (end < 0) {
        if (_bytes.length > 5 * 1024 * 1024) {
          final last = _bytes.last;
          _bytes
            ..clear()
            ..add(last);
        }
        break;
      }
      frames.add(Uint8List.fromList(_bytes.sublist(0, end + 2)));
      _bytes.removeRange(0, end + 2);
    }
    return frames;
  }

  static int _marker(List<int> data, int second, [int from = 0]) {
    for (var i = from; i < data.length - 1; i++) {
      if (data[i] == 0xFF && data[i + 1] == second) return i;
    }
    return -1;
  }
}

/// Shows the Pi camera by reading JPEG frames itself.
///
/// Chrome can play this stream. The phone's built-in page viewer cannot,
/// which is why that box stayed black.
class LiveMjpegView extends StatefulWidget {
  const LiveMjpegView({required this.pageUrl, super.key});

  final String pageUrl;

  @override
  State<LiveMjpegView> createState() => _LiveMjpegViewState();
}

class _LiveMjpegViewState extends State<LiveMjpegView> {
  int _ticket = 0;
  HttpClient? _client;
  Uint8List? _frame;
  String? _error;
  bool _connecting = true;

  @override
  void initState() {
    super.initState();
    unawaited(_open(widget.pageUrl));
  }

  @override
  void didUpdateWidget(LiveMjpegView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageUrl != widget.pageUrl) {
      unawaited(_open(widget.pageUrl));
    }
  }

  @override
  void dispose() {
    _ticket++;
    _client?.close(force: true);
    unawaited(_releaseWifi());
    super.dispose();
  }

  Future<void> _open(String pageUrl) async {
    final ticket = ++_ticket;
    _client?.close(force: true);
    final feed = yoloFeedUri(pageUrl);
    if (!mounted || ticket != _ticket) return;
    setState(() {
      _frame = null;
      _error = feed == null
          ? 'Use a full address, like http://192.168.18.170:5001/'
          : null;
      _connecting = feed != null;
    });
    if (feed == null) return;

    final client = HttpClient();
    _client = client;
    client.connectionTimeout = const Duration(seconds: 8);
    client.findProxy = (_) => 'DIRECT';
    try {
      await _preferWifi();
      if (ticket != _ticket) {
        await _releaseWifi();
        return;
      }
      final request = await client.getUrl(feed);
      if (ticket != _ticket) {
        await _releaseWifi();
        return;
      }
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      await _releaseWifi();
      if (ticket != _ticket) return;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _fail(ticket, 'The Pi answered ${response.statusCode} for $feed');
        return;
      }
      final buffer = JpegFrameBuffer();
      await for (final chunk in response) {
        if (ticket != _ticket || !mounted) return;
        final frames = buffer.add(chunk);
        if (frames.isEmpty) continue;
        setState(() {
          _frame = frames.last;
          _connecting = false;
          _error = null;
        });
      }
      _fail(ticket, 'Camera stream stopped.');
    } on TimeoutException {
      await _releaseWifi();
      _fail(
        ticket,
        'The Pi did not send a picture. Leave the YOLO server running.',
      );
    } on SocketException catch (error) {
      await _releaseWifi();
      _fail(
        ticket,
        error.message.contains('refused')
            ? 'The Pi refused the app. Close Chrome completely, then tap Show camera.'
            : 'Cannot reach the Pi. ${error.message}',
      );
    } catch (error) {
      await _releaseWifi();
      _fail(ticket, '$error');
    }
  }

  Future<void> _preferWifi() async {
    if (!Platform.isAndroid) return;
    try {
      await const MethodChannel('icas/wifi').invokeMethod<bool>('bindWifi');
    } catch (_) {}
  }

  Future<void> _releaseWifi() async {
    if (!Platform.isAndroid) return;
    try {
      await const MethodChannel('icas/wifi').invokeMethod<bool>('unbindWifi');
    } catch (_) {}
  }

  void _fail(int ticket, String message) {
    if (!mounted || ticket != _ticket) return;
    setState(() {
      _connecting = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    return ColoredBox(
      color: Colors.black,
      child: frame != null
          ? Image.memory(
              frame,
              gaplessPlayback: true,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _connecting
                    ? const CircularProgressIndicator()
                    : Text(
                        _error ?? 'Camera not connected',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
              ),
            ),
    );
  }
}
