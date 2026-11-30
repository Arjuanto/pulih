import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'report_store.dart';
import 'sync_service.dart';

const _syncTask = 'pulih.sync';

@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().executeTask((task, inputData) async {
    if (task != _syncTask) return true;
    final store = ReportStore();
    final sync = SyncService(store, onChanged: () {});
    try {
      await sync.start();
    } catch (_) {
      // Best effort; the next scheduled run retries.
    } finally {
      // SQLite is shared per path across isolates; closing here closes the UI's db too.
      sync.dispose();
    }
    return true;
  });
}

Future<void> initBackgroundSync() async {
  if (!Platform.isAndroid || SyncService.apiUrl.isEmpty) return;
  try {
    await Workmanager().initialize(backgroundSyncDispatcher);
    await Workmanager().registerPeriodicTask(
      _syncTask,
      _syncTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  } catch (_) {
    // Foreground sync still runs if background scheduling is unavailable.
  }
}
