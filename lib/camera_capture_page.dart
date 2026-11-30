import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'app_theme.dart';

/// Kamera dalam aplikasi dengan opsi potret dan unggah dari galeri.
///
/// Mengembalikan [XFile] melalui `Navigator.pop`, atau `null` bila ditutup.
class CameraCapturePage extends StatefulWidget {
  const CameraCapturePage({super.key});

  @override
  State<CameraCapturePage> createState() => _CameraCapturePageState();
}

class _CameraCapturePageState extends State<CameraCapturePage>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  bool _initializing = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Biarkan kamera tetap hidup saat galeri atau potret sedang dibuka.
    if (_busy) return;
    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      _controller = null;
      controller?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        !_initializing) {
      _initialize();
    }
  }

  Future<void> _initialize() async {
    if (_initializing) return;
    _initializing = true;
    _error = null;
    final previous = _controller;
    _controller = null;
    if (mounted) setState(() {});
    await previous?.dispose();
    if (!mounted) {
      _initializing = false;
      return;
    }

    CameraController? controller;
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        throw CameraException('NoCamera', 'Kamera tidak ditemukan.');
      }
      controller = CameraController(
        _cameras[_cameraIndex % _cameras.length],
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      try {
        await controller.setFlashMode(FlashMode.off);
      } on CameraException {
        // Sebagian lensa tidak memiliki flash; kamera tetap dapat dipakai.
      }
    } on CameraException catch (error) {
      await controller?.dispose();
      if (!mounted) return;
      _error = _messageFor(error);
    } catch (_) {
      await controller?.dispose();
      if (!mounted) return;
      _error = 'Kamera tidak dapat dibuka. Coba lagi atau pilih dari galeri.';
    } finally {
      _initializing = false;
      if (mounted) setState(() {});
    }
  }

  String _messageFor(CameraException error) => switch (error.code) {
    'CameraAccessDenied' =>
      'Izin kamera diperlukan. Izinkan akses kamera, lalu coba lagi.',
    'CameraAccessDeniedWithoutPrompt' =>
      'Izin kamera dinonaktifkan. Aktifkan melalui pengaturan aplikasi.',
    'CameraAccessRestricted' => 'Akses kamera dibatasi pada perangkat ini.',
    'NoCamera' => 'Kamera tidak ditemukan pada perangkat ini.',
    _ => 'Kamera tidak dapat dibuka. Coba lagi atau pilih dari galeri.',
  };

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (_busy || controller == null || !controller.value.isInitialized) return;
    setState(() => _busy = true);
    try {
      final photo = await controller.takePicture();
      if (mounted) Navigator.of(context).pop(photo);
    } on CameraException {
      _message('Foto gagal diambil. Coba lagi.');
    } catch (_) {
      _message('Foto gagal diambil. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (image != null && mounted) {
        Navigator.of(context).pop(image);
      }
    } catch (_) {
      _message('Gambar tidak dapat dibuka. Periksa izin galeri.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchCamera() async {
    if (_busy || _initializing || _cameras.length < 2) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _initialize();
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (_busy || controller == null || !controller.value.isInitialized) return;
    final next = controller.value.flashMode == FlashMode.torch
        ? FlashMode.off
        : FlashMode.torch;
    try {
      await controller.setFlashMode(next);
      if (mounted) setState(() {});
    } on CameraException {
      _message('Senter kamera tidak tersedia pada lensa ini.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final flashOn = _controller?.value.flashMode == FlashMode.torch;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            _preview(),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 150,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black54, Colors.transparent],
                    ),
                  ),
                ),
              ),
            ),
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 220,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Row(
                      children: [
                        _circleButton(
                          tooltip: 'Tutup kamera',
                          icon: Icons.close,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const Expanded(
                          child: Text(
                            'Ambil foto lokasi',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _circleButton(
                          tooltip: flashOn
                              ? 'Matikan senter'
                              : 'Nyalakan senter',
                          icon: flashOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          onPressed:
                              _controller?.value.isInitialized == true
                              ? _toggleFlash
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (_error != null)
                    _errorPanel()
                  else if (_initializing)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 40),
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  else
                    _controls(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    final size = controller.value.previewSize;
    if (size == null) return CameraPreview(controller);
    final portrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: portrait ? size.height : size.width,
          height: portrait ? size.width : size.height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _circleButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      color: Colors.white,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.32),
        disabledForegroundColor: Colors.white38,
      ),
    );
  }

  Widget _controls() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sideAction(
                icon: Icons.photo_library_outlined,
                label: 'Galeri',
                onTap: _busy ? null : _pickFromGallery,
              ),
              _shutter(),
              _sideAction(
                icon: Icons.cameraswitch_outlined,
                label: 'Balik',
                onTap: _busy || _initializing || _cameras.length < 2
                    ? null
                    : _switchCamera,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sideAction({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 42,
        child: SizedBox(
          width: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.38),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: Icon(
                  icon,
                  color: onTap == null ? Colors.white38 : Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: onTap == null ? Colors.white38 : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shutter() {
    return Semantics(
      button: true,
      label: 'Ambil foto',
      child: GestureDetector(
        onTap: _busy ? null : _capture,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _busy ? Colors.white54 : Colors.white,
            ),
            child: _busy
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.greenDark,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _errorPanel() {
    return Center(
      child: Container(
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 360),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 40,
              color: AppColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.ink, height: 1.4),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _initialize,
                child: const Text('Coba lagi'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _pickFromGallery,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Pilih dari galeri'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
