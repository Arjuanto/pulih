import 'package:flutter/material.dart';

import 'admin_service.dart';
import 'app_theme.dart';
import 'report_store.dart';
import 'risk_map.dart';
import 'recovery_form.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.store});
  final ReportStore store;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  late final AdminService _service;
  final _email = TextEditingController(), _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, Object?>> _decisions = [];
  List<Map<String, Object?>> _recovery = [];

  @override
  void initState() {
    super.initState();
    _service = AdminService(widget.store)..addListener(_refresh);
    _service.init();
  }

  Future<void> _refresh() async {
    final reports = _service.loggedIn
        ? await widget.store.adminReports()
        : <Map<String, dynamic>>[];
    final decisions = await widget.store.decisions();
    final recovery = await widget.store.recoveryQueue();
    if (mounted) {
      setState(() {
        _reports = reports;
        _decisions = decisions;
        _recovery = recovery;
      });
    }
  }

  @override
  void dispose() {
    _service.removeListener(_refresh);
    _service.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _decide(Map<String, dynamic> report, String status) async {
    var text = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          status == 'terverifikasi' ? 'Verifikasi laporan?' : 'Tolak laporan?',
        ),
        content: TextField(
          onChanged: (value) => text = value,
          maxLength: 2000,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan keputusan'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    try {
      await widget.store.queueDecision(report['id'] as String, status, text);
      await _refresh();
      await _service.sync();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Keputusan belum tersimpan. Coba lagi.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Admin desa'),
      actions: [
        if (_service.loggedIn)
          IconButton(
            tooltip: 'Keluar',
            onPressed: _service.busy ? null : _service.logout,
            icon: const Icon(Icons.logout),
          ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: !_service.ready
            ? const CircularProgressIndicator()
            : ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  if (_service.busy) const LinearProgressIndicator(),
                  if (_service.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _service.error!,
                        semanticsLabel: _service.error,
                      ),
                    ),
                  if (!_service.loggedIn)
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Masuk untuk memverifikasi',
                            style: AppText.sectionTitle,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Warga tidak perlu akun. Login pertama memerlukan internet.',
                            style: AppText.body,
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.username],
                            decoration: const InputDecoration(
                              labelText: 'Email admin',
                            ),
                            validator: (value) =>
                                value == null || !value.contains('@')
                                ? 'Isi email valid.'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _password,
                            obscureText: true,
                            autofillHints: const [AutofillHints.password],
                            decoration: const InputDecoration(
                              labelText: 'Kata sandi',
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'Isi kata sandi.'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: _service.busy
                                  ? null
                                  : () async {
                                      if (!_form.currentState!.validate()) {
                                        return;
                                      }
                                      await _service.login(
                                        _email.text,
                                        _password.text,
                                      );
                                      if (mounted && _service.loggedIn) {
                                        _password.clear();
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.greenDark,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: const Text('Masuk'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_service.loggedIn) ...[
                    const Text(
                      'Verifikasi laporan',
                      style: AppText.sectionTitle,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Keputusan offline menunggu pengesahan server. Status publik belum berubah sampai sinkron berhasil.',
                      style: AppText.body,
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: _service.busy ? null : _service.sync,
                      icon: const Icon(Icons.sync),
                      label: const Text('Sinkron sekarang'),
                    ),
                    for (final decision in _decisions)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                decision['error'] as String? ??
                                    'Keputusan ${decision['status']} menunggu sinkron.',
                              ),
                              TextButton(
                                onPressed: _service.busy
                                    ? null
                                    : () async {
                                        await widget.store.removeDecision(
                                          decision['id'] as String,
                                        );
                                        await _refresh();
                                      },
                                child: const Text('Batalkan antrean'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final activity in _recovery)
                      Card(
                        child: ListTile(
                          title: Text(
                            activity['error'] as String? ??
                                'Pemulihan menunggu sinkron',
                          ),
                          trailing: IconButton(
                            tooltip: 'Batalkan antrean pemulihan',
                            icon: const Icon(Icons.close),
                            onPressed: _service.busy
                                ? null
                                : () async {
                                    await widget.store.removeRecovery(
                                      activity['id'] as String,
                                    );
                                    await _refresh();
                                  },
                          ),
                        ),
                      ),
                    if (_reports.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Belum ada laporan tersimpan.'),
                      ),
                    for (final report in _reports)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${report['category']} · Bahaya ${report['danger']}',
                                style: AppText.blockTitle,
                              ),
                              Text(
                                'Status: ${report['status']}',
                                style: AppText.body,
                              ),
                              if (report['verification_note'] != null)
                                Text(
                                  'Catatan: ${report['verification_note']}',
                                  style: AppText.body,
                                ),
                              TextButton(
                                onPressed: () => showReportDetail(
                                  context,
                                  Report(
                                    id: report['id'] as String,
                                    category: report['category'] as String,
                                    danger: report['danger'] as int,
                                    description:
                                        report['description'] as String,
                                    latitude: (report['latitude'] as num)
                                        .toDouble(),
                                    longitude: (report['longitude'] as num)
                                        .toDouble(),
                                    accuracy: (report['accuracy'] as num)
                                        .toDouble(),
                                    anonymous: true,
                                    photos:
                                        (report['local_photo_paths'] as List? ??
                                                [])
                                            .cast<String>(),
                                    createdAt: DateTime.parse(
                                      report['updated_at'] as String,
                                    ),
                                    status: report['status'] as String,
                                    recoveryStatus:
                                        report['recovered'] == true ||
                                            report['recovered'] == 1
                                        ? 'dipulihkan'
                                        : 'Belum ditandai dipulihkan',
                                    activities:
                                        (report['activities'] as List? ?? [])
                                            .cast<Map<String, dynamic>>(),
                                  ),
                                ),
                                child: const Text('Lihat foto dan lokasi'),
                              ),
                              if (report['status'] == 'terverifikasi')
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: _service.busy
                                          ? null
                                          : () async {
                                              final saved =
                                                  await Navigator.of(
                                                    context,
                                                  ).push<bool>(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          RecoveryForm(
                                                            store: widget.store,
                                                            reportId:
                                                                report['id']
                                                                    as String,
                                                          ),
                                                    ),
                                                  );
                                              if (saved == true && mounted) {
                                                await _refresh();
                                                await _service.sync();
                                              }
                                            },
                                      child: const Text('Tambah pemulihan'),
                                    ),
                                    if (report['recovered'] != true &&
                                        report['recovered'] != 1)
                                      TextButton(
                                        onPressed: _service.busy
                                            ? null
                                            : () async {
                                                final accepted = await showDialog<bool>(
                                                  context: context,
                                                  builder: (context) => AlertDialog(
                                                    title: const Text(
                                                      'Tandai lokasi dipulihkan?',
                                                    ),
                                                    content: const Text(
                                                      'Pastikan kondisi lokasi sudah diperiksa. Status akan dikirim ke server.',
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              context,
                                                              false,
                                                            ),
                                                        child: const Text(
                                                          'Batal',
                                                        ),
                                                      ),
                                                      FilledButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              context,
                                                              true,
                                                            ),
                                                        child: const Text(
                                                          'Tandai dipulihkan',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (accepted != true || !mounted) {
                                                  return;
                                                }
                                                // ignore: use_build_context_synchronously
                                                final messenger = ScaffoldMessenger.of(context);
                                                try {
                                                  await widget.store.queueRecovery(
                                                    report['id'] as String,
                                                    {'mark_recovered': true},
                                                  );
                                                  await _refresh();
                                                  await _service.sync();
                                                } catch (_) {
                                                  messenger.showSnackBar(
                                                    const SnackBar(
                                                      content: Text('Status belum tersimpan. Coba lagi.'),
                                                    ),
                                                  );
                                                }
                                              },
                                        child: const Text('Tandai dipulihkan'),
                                      ),
                                  ],
                                ),
                              if (report['status'] == 'menunggu')
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    for (final (status, label) in [
                                      ('terverifikasi', 'Verifikasi'),
                                      ('ditolak', 'Tolak'),
                                    ])
                                      OutlinedButton(
                                        onPressed:
                                            _service.busy ||
                                                _decisions.any(
                                                  (d) =>
                                                      d['report_id'] ==
                                                      report['id'],
                                                )
                                            ? null
                                            : () => _decide(report, status),
                                        child: Text(label),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (_service.hasMore)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 16),
                        child: OutlinedButton(
                          onPressed: _service.loadingMore
                              ? null
                              : () => _service.loadMore(),
                          child: _service.loadingMore
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Muat lebih banyak'),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    ),
  );
}
