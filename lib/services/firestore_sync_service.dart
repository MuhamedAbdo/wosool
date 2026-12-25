import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../models/attendance.dart';
import 'auth_service.dart';

class FirestoreSyncResult {
  const FirestoreSyncResult({
    required this.downloadedRecords,
    required this.uploadedRecords,
  });

  final int downloadedRecords;
  final int uploadedRecords;
}

class FirestoreRestoreResult {
  const FirestoreRestoreResult({
    required this.addedRecords,
    required this.overwrittenRecords,
  });

  final int addedRecords;
  final int overwrittenRecords;
}

class FirestoreSyncService {
  Future<FirestoreSyncResult> syncAttendance() async {
    final user = AuthService.currentUser;
    if (user == null) {
      throw StateError('Sign in before synchronizing attendance.');
    }

    final box = Hive.box<DailyRecord>('attendance');
    final collection = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('attendance');
    final remoteRecords = await collection.get();
    final localDates =
        box.values.map((record) => _dateKey(record.date)).toSet();
    var downloadedRecords = 0;

    for (final document in remoteRecords.docs) {
      final data = document.data();
      final record = DailyRecord.fromJson(data);
      if (localDates.add(_dateKey(record.date))) {
        await box.add(record);
        downloadedRecords++;
      }
    }

    final localRecords = box.values.toList(growable: false);
    final remoteRecordsById = {
      for (final document in remoteRecords.docs) document.id: document,
    };
    final changedRecords = localRecords.where((record) {
      final remote = remoteRecordsById[_dateKey(record.date)];
      return remote == null || !_matches(remote.data(), record);
    }).toList(growable: false);

    for (var offset = 0; offset < changedRecords.length; offset += 450) {
      final batch = FirebaseFirestore.instance.batch();
      final end = (offset + 450).clamp(0, changedRecords.length);
      for (final record in changedRecords.sublist(offset, end)) {
        batch.set(
          collection.doc(_dateKey(record.date)),
          record.toJson(),
        );
      }
      await batch.commit();
    }

    final result = FirestoreSyncResult(
      downloadedRecords: downloadedRecords,
      uploadedRecords: changedRecords.length,
    );
    debugPrint(
      'Attendance sync completed: uploaded=${result.uploadedRecords}, '
      'downloaded=${result.downloadedRecords}',
    );
    return result;
  }

  bool _matches(Map<String, dynamic> remote, DailyRecord local) {
    final remotePrice = remote['priceAtTime'];
    final remoteWorkers = remote['workersStatus'];
    if (remote['date'] != local.date.toIso8601String() ||
        remotePrice is! num ||
        remotePrice.toDouble() != local.priceAtTime ||
        remote['driverName'] != local.driverName ||
        remote['dailyNote'] != local.dailyNote ||
        (remote['isLocked'] ?? false) != local.isLocked ||
        remoteWorkers is! Map ||
        remoteWorkers.length != local.workersStatus.length) {
      return false;
    }

    for (final entry in local.workersStatus.entries) {
      final remoteStatus = remoteWorkers[entry.key];
      if (remoteStatus is! num || remoteStatus.toDouble() != entry.value) {
        return false;
      }
    }
    return true;
  }

  String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// Restores attendance records from cloud backup.
  /// - Only downloads records for the current user (users/{uid}/attendance).
  /// - For dates that exist locally: overwrites local records with cloud data.
  /// - For dates that don't exist locally: adds them as new records.
  /// Returns counts of added and overwritten records.
  Future<FirestoreRestoreResult> restoreBackup() async {
    final user = AuthService.currentUser;
    if (user == null) {
      throw StateError('Sign in before restoring backup.');
    }

    final box = Hive.box<DailyRecord>('attendance');
    final collection = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('attendance');

    final remoteSnapshot = await collection.get();

    if (remoteSnapshot.docs.isEmpty) {
      debugPrint('Restore: cloud backup is empty');
      return const FirestoreRestoreResult(
        addedRecords: 0,
        overwrittenRecords: 0,
      );
    }

    // Build map of local records by date key for efficient lookup
    final localRecordsByDate = <String, DailyRecord>{};
    final localKeys = <String>[];
    for (final record in box.values) {
      final key = _dateKey(record.date);
      localRecordsByDate[key] = record;
      localKeys.add(key);
    }

    var addedRecords = 0;
    var overwrittenRecords = 0;

    // Process each remote record
    for (final document in remoteSnapshot.docs) {
      final data = document.data();
      final record = DailyRecord.fromJson(data);
      final dateKey = _dateKey(record.date);

      if (localRecordsByDate.containsKey(dateKey)) {
        // Date exists locally - overwrite it
        final localRecord = localRecordsByDate[dateKey]!;
        final localIndex = box.values.toList().indexOf(localRecord);
        if (localIndex >= 0) {
          await box.putAt(localIndex, record);
          overwrittenRecords++;
          debugPrint('Restore: overwrote record for $dateKey');
        }
      } else {
        // Date doesn't exist locally - add it
        await box.add(record);
        addedRecords++;
        debugPrint('Restore: added record for $dateKey');
      }
    }

    debugPrint(
      'Restore completed: added=$addedRecords, overwritten=$overwrittenRecords',
    );

    return FirestoreRestoreResult(
      addedRecords: addedRecords,
      overwrittenRecords: overwrittenRecords,
    );
  }
}
