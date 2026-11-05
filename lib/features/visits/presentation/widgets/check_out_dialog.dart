import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/form_values.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/location_picker.dart';

/// Ziyaret cikis (check-out) bilgisini toplar ve [onSubmit] ile kaydeder.
/// Istek diyalog icinde yapilir; hata diyalogda gosterilir, diyalog yalniz
/// basarida `true` ile kapanir.
class CheckOutDialog extends StatefulWidget {
  const CheckOutDialog({super.key, required this.onSubmit});

  /// Hata metni doner (null = basarili).
  final Future<String?> Function(Map<String, dynamic> body) onSubmit;

  @override
  State<CheckOutDialog> createState() => _CheckOutDialogState();
}

class _CheckOutDialogState extends State<CheckOutDialog> {
  final _outcome = TextEditingController();
  final _notes = TextEditingController();
  double? _lat;
  double? _lng;
  bool _busy = false;
  String? _error;

  bool get _dirty =>
      _outcome.text.trim().isNotEmpty ||
      _notes.text.trim().isNotEmpty ||
      _lat != null;

  @override
  void dispose() {
    _outcome.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = <String, dynamic>{};
    putText(body, 'outcome', _outcome.text, editing: false);
    putText(body, 'notes', _notes.text, editing: false);
    if (_lat != null) body['check_out_lat'] = _lat;
    if (_lng != null) body['check_out_lng'] = _lng;
    final err = await widget.onSubmit(body);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_busy && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _cancel();
      },
      child: AlertDialog(
        title: const Text('Ziyaretten çıkış'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    'Çıkış yapılınca ziyaret kapanır ve anket yanıtları kilitlenir.',
                    style: TextStyle(fontSize: 13, color: p.ink2)),
                const SizedBox(height: 12),
                TextField(
                  controller: _outcome,
                  enabled: !_busy,
                  maxLength: 255,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Sonuç', counterText: ''),
                ),
                const SizedBox(height: 12),
                LocationPickerField(
                  label: 'Çıkış konumu',
                  lat: _lat,
                  lng: _lng,
                  enabled: !_busy,
                  onChanged: (lat, lng) => setState(() {
                    _lat = lat;
                    _lng = lng;
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notes,
                  enabled: !_busy,
                  maxLines: 3,
                  maxLength: 2000,
                  onChanged: (_) => setState(() {}),
                  decoration:
                      const InputDecoration(labelText: 'Not', counterText: ''),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(color: p.danger, fontSize: 13)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: _busy ? null : _cancel, child: const Text('Vazgeç')),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Çıkışı tamamla'),
          ),
        ],
      ),
    );
  }
}
