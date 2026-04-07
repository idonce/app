import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

final historyControllerProvider = AsyncNotifierProvider<HistoryController,
    List<Map<String, dynamic>>>(HistoryController.new);

class HistoryController extends AsyncNotifier<List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> build() async {
    final storage = ref.read(identityStorageProvider);
    final history = await storage.getVerificationHistory();
    log('History fetched: ${history.length} entries', name: 'idonce.history');
    return history;
  }
}

final auditLogProvider = AsyncNotifierProvider<AuditLogController,
    List<Map<String, dynamic>>>(AuditLogController.new);

class AuditLogController extends AsyncNotifier<List<Map<String, dynamic>>> {
  @override
  Future<List<Map<String, dynamic>>> build() async {
    final storage = ref.read(identityStorageProvider);
    final auditLog = await storage.getAuditLog();
    log('Audit log fetched: ${auditLog.length} entries', name: 'idonce.history');
    return auditLog;
  }
}
