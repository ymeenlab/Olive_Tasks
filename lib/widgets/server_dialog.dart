import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/sync_service.dart';

/// Lets the API address be changed on the device without rebuilding the app.
Future<void> showServerDialog(BuildContext context, SyncService sync) async {
  final url = await showDialog<String>(
    context: context,
    builder: (_) => _ServerDialog(initial: sync.api.baseUrl),
  );
  if (url == null) return;
  var cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
  if (cleaned.isNotEmpty && !cleaned.contains('://')) cleaned = 'http://$cleaned';
  sync.api.baseUrl = cleaned.isEmpty ? ApiService.defaultBaseUrl : cleaned;
  await sync.db.writeSetting('api_url', sync.api.baseUrl);
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog({required this.initial});
  final String initial;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Server address'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(helperText: 'Leave empty for the default'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
