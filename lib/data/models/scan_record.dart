import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/activity_product.dart';
import 'product.dart';
import 'product_analysis.dart';
import 'risk_level.dart';

class ScanRecord {
  const ScanRecord({
    required this.id,
    required this.product,
    required this.riskLevel,
    required this.additiveCodes,
    required this.isConsumed,
    required this.scannedAt,
    this.warning,
    this.consumedAt,
  });

  final String id;
  final Product product;
  final String riskLevel;
  final List<String> additiveCodes;
  final String? warning;
  final bool isConsumed;
  final DateTime scannedAt;
  final DateTime? consumedAt;

  ProductSafety get safety => switch (riskLevel.toLowerCase()) {
        'bahaya' => ProductSafety.bahaya,
        'waspada' => ProductSafety.waspada,
        _ => ProductSafety.aman,
      };

  factory ScanRecord.fromAnalysis(
    ProductAnalysis analysis, {
    required String id,
    bool isConsumed = false,
    DateTime? scannedAt,
    DateTime? consumedAt,
  }) {
    final risk = analysis.personalizedRisk ?? analysis.overallRisk;
    final riskString = switch (risk) {
      RiskLevel.bahaya => 'bahaya',
      RiskLevel.waspada => 'waspada',
      RiskLevel.aman => 'aman',
      null => 'waspada',
    };

    String? warning;
    final userWarnings = analysis.triggeredUserWarnings;
    final riskyAdditives = analysis.additives
        .where((a) => a.riskLevel != RiskLevel.aman)
        .toList();
    if (userWarnings.isNotEmpty) {
      final firstWarning = userWarnings.first;
      final names =
          firstWarning.additives.map((a) => a.displayName).join(', ');
      warning =
          'Peringatan ${firstWarning.condition.label}: mengandung $names.';
    } else if (riskyAdditives.isNotEmpty) {
      final top = riskyAdditives.first;
      warning = 'Mengandung ${top.displayName}. ${top.summary}';
    } else if (!analysis.hasIngredientData) {
      warning = 'Data komposisi belum lengkap; harap periksa label kemasan.';
    }

    return ScanRecord(
      id: id,
      product: analysis.product,
      riskLevel: riskString,
      additiveCodes: analysis.additives.map((a) => a.eNumber ?? a.id).toList(),
      warning: warning,
      isConsumed: isConsumed,
      scannedAt: scannedAt ?? DateTime.now(),
      consumedAt: consumedAt,
    );
  }

  factory ScanRecord.fromJson(Map<String, dynamic> json, {String? id}) {
    DateTime parseDate(Object? raw, {required DateTime fallback}) {
      if (raw is Timestamp) return raw.toDate();
      if (raw != null) {
        return DateTime.tryParse(raw.toString()) ?? fallback;
      }
      return fallback;
    }

    final rawConsumedAt = json['consumedAt'];
    final productMap = json['product'] is Map
        ? Map<String, dynamic>.from(json['product'] as Map)
        : <String, dynamic>{
            'barcode': json['barcode'] ?? '',
            'name': json['productName'] ?? '',
            'brand': json['brand'],
          };

    return ScanRecord(
      id: id ?? (json['id'] as String? ?? ''),
      product: Product.fromJson(productMap),
      riskLevel: (json['riskLevel'] as String? ?? 'aman').toLowerCase(),
      additiveCodes: (json['additiveCodes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      warning: json['warning'] as String?,
      isConsumed: json['isConsumed'] as bool? ?? false,
      scannedAt: parseDate(json['scannedAt'], fallback: DateTime.now()),
      consumedAt: rawConsumedAt == null
          ? null
          : parseDate(rawConsumedAt, fallback: DateTime.now()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'barcode': product.barcode,
        'productName': product.name,
        'brand': product.brand,
        'riskLevel': riskLevel,
        'additiveCodes': additiveCodes,
        'warning': warning,
        'isConsumed': isConsumed,
        'scannedAt': Timestamp.fromDate(scannedAt),
        'consumedAt':
            consumedAt != null ? Timestamp.fromDate(consumedAt!) : null,
        'product': product.toJson(),
      };

  ScanRecord copyWith({
    String? id,
    Product? product,
    String? riskLevel,
    List<String>? additiveCodes,
    String? warning,
    bool? isConsumed,
    DateTime? scannedAt,
    DateTime? consumedAt,
  }) {
    return ScanRecord(
      id: id ?? this.id,
      product: product ?? this.product,
      riskLevel: riskLevel ?? this.riskLevel,
      additiveCodes: additiveCodes ?? this.additiveCodes,
      warning: warning ?? this.warning,
      isConsumed: isConsumed ?? this.isConsumed,
      scannedAt: scannedAt ?? this.scannedAt,
      consumedAt: consumedAt ?? this.consumedAt,
    );
  }

  ActivityProduct toActivityProduct() {
    final hh = scannedAt.hour.toString().padLeft(2, '0');
    final mm = scannedAt.minute.toString().padLeft(2, '0');
    final nutrition = product.nutrition;

    return ActivityProduct(
      brand: (product.brand?.trim().isNotEmpty ?? false)
          ? product.brand!.trim().toUpperCase()
          : 'PRODUK KEMASAN',
      title: product.name,
      time: '$hh:$mm',
      location: product.barcode.isNotEmpty
          ? 'Barcode ${product.barcode}'
          : 'Pindai Produk',
      safety: safety,
      icon: _inferIcon(),
      calories: (nutrition.energyKcal ?? 0).round(),
      sugar: (nutrition.sugarsG ?? 0).round(),
      fiber: (nutrition.fiberG ?? 0).round(),
      protein: (nutrition.proteinsG ?? 0).round(),
      sodium: (nutrition.sodiumMg ?? 0).round(),
      date: scannedAt,
      isConsumed: isConsumed,
      warning: warning,
    );
  }

  IconData _inferIcon() {
    final text =
        '${product.name} ${product.categoryTags.join(' ')}'.toLowerCase();
    if (text.contains('drink') ||
        text.contains('beverage') ||
        text.contains('minuman') ||
        text.contains('tea') ||
        text.contains('juice') ||
        text.contains('water') ||
        text.contains('milk') ||
        text.contains('susu')) {
      return Icons.local_drink_rounded;
    }
    if (text.contains('coffee') || text.contains('kopi')) {
      return Icons.local_cafe_rounded;
    }
    if (text.contains('cookie') ||
        text.contains('biscuit') ||
        text.contains('biskuit') ||
        text.contains('snack') ||
        text.contains('wafer')) {
      return Icons.cookie_outlined;
    }
    return Icons.fastfood_rounded;
  }
}
