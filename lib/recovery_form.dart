import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_theme.dart';
import 'photo_processor.dart';
import 'report_store.dart';

class RecoveryForm extends StatefulWidget {
  const RecoveryForm({super.key, required this.store, required this.reportId});
  final ReportStore store;
  final String reportId;

  @override
  State<RecoveryForm> createState() => _RecoveryFormState();
}

class _RecoveryFormState extends State<RecoveryForm> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController(), _note = TextEditingController();
  String? _type, _before, _after;
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _photo(String phase, ImageSource source) async {
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (mounted && file != null) {
        setState(() {
          if (phase == 'before') {
            _before = file.path;
          } else {
            _after = file.path;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat mengambil foto. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_before == null || _after == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto sebelum dan sesudah wajib diisi.')),
      );
      return;
    }
    setState(() => _busy = true);
    File? before, after;
    try {
      before = await preparePhoto(_before!);
      after = await preparePhoto(_after!);
      await widget.store.queueRecovery(
        widget.reportId,
        {
          'type': _type,
          'quantity': int.parse(_quantity.text),
          'note': _note.text.trim(),
          'date': _date.toIso8601String().substring(0, 10),
        },
        before: before.path,
        after: after.path,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aktivitas belum tersimpan. Isian tetap tersedia.'),
          ),
        );
      }
    } finally {
      for (final photo in [before, after]) {
        try {
          await photo?.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Catat pemulihan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: AbsorbPointer(
            absorbing: _busy,
            child: Form(
              key: _form,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  const Text(
                    'Tersimpan offline. Publik melihat aktivitas setelah sinkron berhasil.',
                    style: AppText.body,
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Jenis kegiatan *',
                    ),
                    items:
                        ['penanaman', 'pagar pengaman', 'kolam ikan', 'lainnya']
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type),
                              ),
                            )
                            .toList(),
                    onChanged: (value) => _type = value,
                    validator: (value) =>
                        value == null ? 'Pilih jenis kegiatan.' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah (bibit untuk penanaman) *',
                    ),
                    validator: (value) {
                      final number = int.tryParse(value ?? '');
                      return number == null || number < 0 || number > 100000000
                          ? 'Isi jumlah 0–100000000.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _note,
                    maxLength: 2000,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_month),
                    label: Text(
                      'Tanggal: ${_date.toIso8601String().substring(0, 10)}',
                    ),
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (mounted && date != null) setState(() => _date = date);
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (phase, label, path) in [
                        ('before', 'Sebelum', _before),
                        ('after', 'Sesudah', _after),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Column(
                              children: [
                                Text(label, style: AppText.blockTitle),
                                const SizedBox(height: 8),
                                if (path != null)
                                  Image.file(
                                    File(path),
                                    height: 140,
                                    cacheWidth: 400,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, error, stack) =>
                                        const Text('Foto tidak terbaca'),
                                  ),
                                TextButton(
                                  onPressed: () =>
                                      _photo(phase, ImageSource.camera),
                                  child: Text('Kamera $label'),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _photo(phase, ImageSource.gallery),
                                  child: Text('Galeri $label'),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(
                      _busy ? 'Memproses…' : 'Simpan aktivitas offline',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
