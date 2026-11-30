import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'camera_capture_page.dart';
import 'photo_processor.dart';
import 'report_store.dart';

class ReportForm extends StatefulWidget {
  const ReportForm({
    super.key,
    required this.store,
    this.autoOpenCamera = false,
    this.existing,
  });
  final ReportStore store;

  /// Membuka kamera segera setelah formulir tampil.
  final bool autoOpenCamera;

  /// Laporan yang sedang diedit (hanya status menunggu).
  final Report? existing;

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _contact = TextEditingController();
  final _photos = <XFile>[];
  String? _category, _locationError;
  int? _danger;
  Position? _position;
  bool _anonymous = true, _locating = false, _saving = false, _picking = false;

  /// Set once the report is stored, so closing the form cannot write the
  /// cleared draft back.
  bool _submitted = false;
  Timer? _draftTimer;

  bool get _uncertain =>
      _position != null &&
      (_position!.accuracy > 50 ||
          DateTime.now().difference(_position!.timestamp).inMinutes >= 5);

  @override
  void initState() {
    super.initState();
    _loadExisting();
    if (widget.existing == null) {
      _locate();
      _preparePhotos();
      _loadDraft();
    }
  }

  void _loadExisting() {
    final r = widget.existing;
    if (r == null) return;
    _category = r.category;
    _danger = r.danger;
    _description.text = r.description;
    _anonymous = r.anonymous;
    _contact.text = r.contact ?? '';
  }

  Future<void> _preparePhotos() async {
    await _recoverPhotos();
    if (!mounted || !widget.autoOpenCamera) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _picking || _photos.length >= 3) return;
    await _pick(ImageSource.camera);
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _saveDraft();
    _description.dispose();
    _contact.dispose();
    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Aktifkan layanan lokasi, lalu coba lagi.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
          'Izin lokasi diperlukan. Izinkan melalui pengaturan aplikasi.',
        );
      }
      final cached = await Geolocator.getLastKnownPosition();
      if (!mounted) return;
      if (cached != null && _position == null) {
        setState(() => _position = cached);
      }
      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted) setState(() => _position = current);
    } catch (error) {
      if (mounted) {
        setState(
          () => _locationError = _position == null
              ? (error is Exception &&
                        error.toString().startsWith('Exception: ')
                    ? error.toString().substring(11)
                    : 'GPS belum tersedia. Tunggu di tempat terbuka, lalu coba lagi.')
              : 'GPS belum diperbarui. Koordinat terakhir dapat digunakan.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _recoverPhotos() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      if (!mounted) return;
      if (response.files != null) {
        setState(
          () => _photos.addAll(response.files!.take(3 - _photos.length)),
        );
      }
      if (response.exception != null) {
        _message('Foto belum dapat dipulihkan. Pilih ulang.');
      }
    } catch (_) {
      _message('Pemulihan foto gagal. Anda tetap dapat memilih foto baru.');
    }
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _picking = true);
    try {
      final XFile? image;
      if (source == ImageSource.camera) {
        image = await Navigator.of(context).push<XFile>(
          MaterialPageRoute(builder: (_) => const CameraCapturePage()),
        );
      } else {
        image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1920,
          imageQuality: 85,
        );
      }
      if (image != null && mounted && _photos.length < 3) {
        final photo = image;
        setState(() => _photos.add(photo));
        _scheduleDraftSave();
      }
    } catch (_) {
      _message(
        'Foto tidak dapat dibuka. Periksa izin kamera atau pilih dari galeri.',
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _loadDraft() async {
    if (widget.existing != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('report_draft');
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _category = data['category'] as String?;
        _danger = data['danger'] as int?;
        _description.text = data['description'] as String? ?? '';
        _contact.text = data['contact'] as String? ?? '';
        _anonymous = data['anonymous'] as bool? ?? true;
        final paths = (data['photoPaths'] as List? ?? []).cast<String>();
        for (final path in paths) {
          if (File(path).existsSync()) _photos.add(XFile(path));
        }
      });
    } catch (_) {}
  }

  void _scheduleDraftSave() {
    if (widget.existing != null) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(seconds: 1), _saveDraft);
  }

  Future<void> _saveDraft() async {
    if (widget.existing != null || _submitted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = <String, dynamic>{
        'category': _category,
        'danger': _danger,
        'description': _description.text,
        'contact': _contact.text,
        'anonymous': _anonymous,
        'photoPaths': _photos.map((p) => p.path).toList(),
      };
      await prefs.setString('report_draft', jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('report_draft');
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final existing = widget.existing;
    if (existing != null) {
      setState(() => _saving = true);
      try {
        final updated = await widget.store.updateReport(
          id: existing.id,
          category: _category!,
          danger: _danger!,
          description: _description.text,
          anonymous: _anonymous,
          contact: _anonymous ? null : _contact.text.trim(),
        );
        if (!updated) {
          _message('Laporan sudah diverifikasi sehingga tidak dapat diubah.');
          return;
        }
        if (mounted) Navigator.pop(context, true);
      } catch (_) {
        _message('Laporan belum tersimpan. Coba lagi.');
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }
    if (_photos.isEmpty) {
      _message('Tambahkan minimal satu foto.');
      return;
    }
    if (_position == null) {
      _message('Koordinat wajib tersedia. Coba GPS lagi.');
      return;
    }
    setState(() => _saving = true);
    final position = _position!;
    final prepared = <File>[];
    try {
      if (_uncertain || _locating || _locationError != null) {
        final accepted = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Gunakan koordinat terbaik yang ada?'),
            content: Text(
              'Akurasi ±${position.accuracy.round()} m. '
              'GPS belum pasti atau koordinat sudah lama. '
              'Pastikan Anda berada di lokasi laporan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Tunggu GPS'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Simpan dengan peringatan'),
              ),
            ],
          ),
        );
        if (accepted != true || !mounted) return;
      }
      for (final photo in _photos) {
        prepared.add(await preparePhoto(photo.path));
      }
      await widget.store.save(
        category: _category!,
        danger: _danger!,
        description: _description.text,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        anonymous: _anonymous,
        contact: _anonymous ? null : _contact.text.trim(),
        photoPaths: prepared.map((photo) => photo.path).toList(),
      );
      _submitted = true;
      for (final photo in _photos) {
        try {
          await File(photo.path).delete();
        } catch (_) {}
      }
      await _clearDraft();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      _message(
        'Laporan belum tersimpan. Periksa ruang penyimpanan, lalu coba lagi. '
        'Isian tetap tersedia.',
      );
    } finally {
      for (final photo in prepared) {
        try {
          await photo.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Lapor lokasi' : 'Edit laporan'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: AbsorbPointer(
            absorbing: _saving,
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
                    'Catat kondisi, bantu pemulihan.',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Bisa disimpan tanpa internet, di tempat aman saat '
                    'mengambil foto.',
                    style: TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: Report.categories
                        .map(
                          (category) => DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _category = value);
                      _scheduleDraftSave();
                    },
                    validator: (value) =>
                        value == null ? 'Pilih kategori.' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _danger,
                    decoration: const InputDecoration(
                      labelText: 'Tingkat bahaya',
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 · Rendah')),
                      DropdownMenuItem(value: 2, child: Text('2 · Sedang')),
                      DropdownMenuItem(value: 3, child: Text('3 · Tinggi')),
                    ],
                    onChanged: (value) {
                      setState(() => _danger = value);
                      _scheduleDraftSave();
                    },
                    validator: (value) =>
                        value == null ? 'Pilih tingkat bahaya.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _description,
                    maxLines: 3,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi (opsional)',
                    ),
                    onChanged: (_) => _scheduleDraftSave(),
                  ),
                  const SizedBox(height: 12),
                  if (widget.existing == null) ...[
                    const Text('Foto lokasi *'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _photos.length; i++)
                          SizedBox(
                            width: 112,
                            height: 112,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(
                                    File(_photos[i].path),
                                    cacheWidth: 300,
                                    fit: BoxFit.cover,
                                    semanticLabel: 'Foto lokasi ${i + 1}',
                                    errorBuilder: (_, error, stack) =>
                                        const Center(
                                          child: Text('Foto tidak terbaca'),
                                        ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: IconButton.filled(
                                    tooltip: 'Hapus foto ${i + 1}',
                                    onPressed: () {
                                      setState(() => _photos.removeAt(i));
                                      _scheduleDraftSave();
                                    },
                                    icon: const Icon(Icons.close, size: 18),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_photos.length < 3)
                          SizedBox(
                            width: 112,
                            height: 112,
                            child: OutlinedButton(
                              onPressed: _picking
                                  ? null
                                  : () => _pick(ImageSource.camera),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.camera_alt_outlined),
                                  SizedBox(height: 4),
                                  Text('Kamera'),
                                ],
                              ),
                            ),
                          ),
                        if (_photos.length < 3)
                          SizedBox(
                            width: 112,
                            height: 112,
                            child: OutlinedButton(
                              onPressed: _picking
                                  ? null
                                  : () => _pick(ImageSource.gallery),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.photo_library_outlined),
                                  SizedBox(height: 4),
                                  Text('Galeri'),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Koordinat GPS',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _position == null
                                ? 'Belum ada koordinat.'
                                : '${_position!.latitude.toStringAsFixed(6)}, '
                                      '${_position!.longitude.toStringAsFixed(6)}',
                          ),
                          if (_position != null)
                            Text(
                              'Akurasi ±${_position!.accuracy.round()} m',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          if (_uncertain)
                            const Text(
                              'Akurasi rendah atau koordinat lama. Pastikan '
                              'Anda di lokasi.',
                              style: TextStyle(color: Colors.orange),
                            ),
                          if (_locating)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: LinearProgressIndicator(),
                            ),
                          if (_locationError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _locationError!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: _locating ? null : _locate,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Perbarui GPS'),
                              ),
                              TextButton.icon(
                                onPressed: _locating
                                    ? null
                                    : () => Geolocator.openLocationSettings(),
                                icon: const Icon(Icons.settings),
                                label: const Text('Pengaturan izin'),
                              ),
                              TextButton.icon(
                                onPressed: _locating
                                    ? null
                                    : () => Geolocator.openAppSettings(),
                                icon: const Icon(Icons.settings_applications),
                                label: const Text('Pengaturan GPS'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Kirim anonim'),
                    subtitle: const Text(
                      'Identitas tidak dicantumkan pada laporan.',
                    ),
                    value: _anonymous,
                    onChanged: (value) {
                      setState(() => _anonymous = value);
                      _scheduleDraftSave();
                    },
                  ),
                  if (!_anonymous)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextFormField(
                        controller: _contact,
                        maxLength: 200,
                        decoration: const InputDecoration(
                          labelText: 'Kontak (telepon/email)',
                          hintText: 'Agar petugas dapat menghubungi Anda',
                        ),
                        onChanged: (_) => _scheduleDraftSave(),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _saving || _picking ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _saving ? 'Menyimpan…' : 'Simpan laporan offline',
                      ),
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
