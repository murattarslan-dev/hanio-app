import 'package:flutter/material.dart';

import '../../../../core/widgets/location_picker.dart';

/// Ziyaret cikis (check-out) bilgisi toplar. Sonuc govdesini dondurur (iptalde null).
class CheckOutDialog extends StatefulWidget {
  const CheckOutDialog({super.key});

  @override
  State<CheckOutDialog> createState() => _CheckOutDialogState();
}

class _CheckOutDialogState extends State<CheckOutDialog> {
  final _outcome = TextEditingController();
  final _notes = TextEditingController();
  double? _lat;
  double? _lng;

  @override
  void dispose() {
    _outcome.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cikis (check-out)'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _outcome,
                decoration: const InputDecoration(labelText: 'Sonuc'),
              ),
              const SizedBox(height: 12),
              LocationPickerField(
                label: 'Cikis konumu',
                lat: _lat,
                lng: _lng,
                onChanged: (lat, lng) => setState(() {
                  _lat = lat;
                  _lng = lng;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Not'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Iptal')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            if (_outcome.text.trim().isNotEmpty)
              'outcome': _outcome.text.trim(),
            if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
            if (_lat != null) 'check_out_lat': _lat,
            if (_lng != null) 'check_out_lng': _lng,
          }),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}
