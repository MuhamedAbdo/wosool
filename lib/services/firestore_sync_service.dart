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
}
