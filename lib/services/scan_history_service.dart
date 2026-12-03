import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/models/product.dart';
import '../data/models/product_analysis.dart';
import '../data/models/scan_record.dart';
import 'auth_service.dart';

class ScanHistoryService extends ChangeNotifier {
  static final ScanHistoryService instance = ScanHistoryService._internal();
  factory ScanHistoryService() => instance;
  ScanHistoryService._internal();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  String? get _uid => AuthService().currentUser?.id;

  CollectionReference<Map<String, dynamic>>? _collectionForUser(String? uid) {
    if (uid == null || uid.trim().isEmpty) return null;
    return _firestore.collection('users').doc(uid).collection('scan_history');
  }

  String buildDailyRecordId(Product product, {DateTime? date}) {
    final now = date ?? DateTime.now();
    final dayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final rawKey = product.barcode.trim().isNotEmpty
        ? product.barcode.trim()
        : product.name.trim().toLowerCase();
    final safeKey = rawKey
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return '${dayKey}_$safeKey';
  }

  Stream<List<ScanRecord>> streamRecords({int limit = 100}) {
    final uid = _uid;
    final col = _collectionForUser(uid);
    if (col == null) {
      return Stream.value(const []);
    }

    return col
        .orderBy('scannedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ScanRecord.fromJson(doc.data(), id: doc.id))
              .toList(),
        );
  }

  Future<List<ScanRecord>> getRecords({int limit = 100}) async {
    final col = _collectionForUser(_uid);
    if (col == null) return const [];

    final snapshot =
        await col.orderBy('scannedAt', descending: true).limit(limit).get();
    return snapshot.docs
        .map((doc) => ScanRecord.fromJson(doc.data(), id: doc.id))
        .toList();
  }

  Future<ScanRecord?> getTodayRecordForProduct(Product product) async {
    final col = _collectionForUser(_uid);
    if (col == null) return null;

    final recordId = buildDailyRecordId(product);
    final doc = await col.doc(recordId).get();
    if (!doc.exists || doc.data() == null) return null;
    return ScanRecord.fromJson(doc.data()!, id: doc.id);
  }

  Future<ScanRecord?> recordScan(
    ProductAnalysis analysis, {
    bool? isConsumed,
  }) async {
    final col = _collectionForUser(_uid);
    if (col == null) return null;

    final now = DateTime.now();
    final recordId = buildDailyRecordId(analysis.product, date: now);
    final docRef = col.doc(recordId);

    bool effectiveConsumed = isConsumed ?? false;
    DateTime? effectiveConsumedAt = effectiveConsumed ? now : null;

    if (isConsumed == null) {
      final existing = await docRef.get();
      if (existing.exists && existing.data() != null) {
        final existingRecord =
            ScanRecord.fromJson(existing.data()!, id: existing.id);
        effectiveConsumed = existingRecord.isConsumed;
        effectiveConsumedAt = existingRecord.consumedAt;
      }
    }

    final record = ScanRecord.fromAnalysis(
      analysis,
      id: recordId,
      isConsumed: effectiveConsumed,
      scannedAt: now,
      consumedAt: effectiveConsumedAt,
    );

    await docRef.set(record.toJson(), SetOptions(merge: true));
    notifyListeners();
    return record;
  }

  Future<void> setConsumed(String recordId, bool isConsumed) async {
    final col = _collectionForUser(_uid);
    if (col == null || recordId.trim().isEmpty) return;

    await col.doc(recordId).update({
      'isConsumed': isConsumed,
      'consumedAt': isConsumed ? Timestamp.fromDate(DateTime.now()) : null,
    });
    notifyListeners();
  }

  Future<void> deleteRecord(String recordId) async {
    final col = _collectionForUser(_uid);
    if (col == null || recordId.trim().isEmpty) return;

    await col.doc(recordId).delete();
    notifyListeners();
  }
}
