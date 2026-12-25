import 'dart:io';

import 'package:flutter/services.dart';

class BackupProtectionUnavailable implements Exception {
  const BackupProtectionUnavailable();
}

/// Require a positive read-back before opening SQLite or starting another save.
Future<void> excludeLedgerFromBackup(Directory directory) async {
  const channel = MethodChannel('paisapilot/backup');
  try {
    final excluded = await channel
        .invokeMethod<bool>('excludeLedger', directory.path)
        .timeout(const Duration(seconds: 5));
    if (excluded == true) return;
  } on Object {
    // Missing plugin, native errors and timeouts all leave the ledger closed.
  }
  throw const BackupProtectionUnavailable();
}
