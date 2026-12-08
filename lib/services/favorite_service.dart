import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/models/product.dart';
import 'auth_service.dart';

class FavoriteService extends ChangeNotifier {
  static final FavoriteService instance = FavoriteService._internal();
  factory FavoriteService() => instance;

  FavoriteService._internal() {
    AuthService().addListener(_onAuthChanged);
  }

  final List<Product> _favorites = [];
  bool _initialized = false;
  String? _activeUid;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  String? get _uid => AuthService().currentUser?.id;

  List<Product> get favorites => List.unmodifiable(_favorites);

  CollectionReference<Map<String, dynamic>>? _collectionForUser(String? uid) {
    if (uid == null || uid.trim().isEmpty) return null;
    return _firestore.collection('users').doc(uid).collection('favorites');
  }

  void _onAuthChanged() {
    final newUid = _uid;
    if (newUid == _activeUid) return;
    _activeUid = newUid;
    _initialized = false;
    if (newUid == null) {
      _favorites.clear();
      notifyListeners();
    } else {
      initialize(forceReload: true);
    }
  }

  Future<void> initialize({bool forceReload = false}) async {
    final uid = _uid;
    if (_initialized && !forceReload && uid == _activeUid) return;
    _activeUid = uid;

    final col = _collectionForUser(uid);
    if (col == null) {
      _favorites.clear();
      _initialized = true;
      notifyListeners();
      return;
    }

    try {
      final snapshot = await col.orderBy('savedAt', descending: true).get();
      _favorites
        ..clear()
        ..addAll(
          snapshot.docs.map((doc) {
            final data = doc.data();
            final productMap = data['product'] is Map
                ? Map<String, dynamic>.from(data['product'] as Map)
                : data;
            return Product.fromJson(productMap);
          }),
        );
      _initialized = true;
      notifyListeners();
    } catch (_) {
      _initialized = true;
    }
  }

  bool isFavorite(Product product) {
    return _favorites.any((item) => _isSameProduct(item, product));
  }

  bool isFavoriteBarcode(String barcode) {
    if (barcode.trim().isEmpty) return false;
    return _favorites.any((item) => item.barcode == barcode.trim());
  }

  Future<bool> toggleFavorite(Product product) async {
    await initialize();
    final existingIndex =
        _favorites.indexWhere((item) => _isSameProduct(item, product));

    late final bool added;
    if (existingIndex != -1) {
      _favorites.removeAt(existingIndex);
      added = false;
    } else {
      _favorites.insert(0, product);
      added = true;
    }
    notifyListeners();

    final col = _collectionForUser(_uid);
    if (col != null) {
      final docId = _docIdFor(product);
      try {
        if (added) {
          await col.doc(docId).set({
            'id': docId,
            'savedAt': FieldValue.serverTimestamp(),
            'product': product.toJson(),
          });
        } else {
          await col.doc(docId).delete();
        }
      } catch (_) {
        // Revert optimistic state if Firestore write fails
        if (added) {
          _favorites.removeWhere((item) => _isSameProduct(item, product));
        } else {
          _favorites.insert(
            existingIndex.clamp(0, _favorites.length),
            product,
          );
        }
        notifyListeners();
        rethrow;
      }
    }

    return added;
  }

  Future<void> removeFavorite(Product product) async {
    await initialize();
    final existingIndex =
        _favorites.indexWhere((item) => _isSameProduct(item, product));
    if (existingIndex == -1) return;

    final removed = _favorites.removeAt(existingIndex);
    notifyListeners();

    final col = _collectionForUser(_uid);
    if (col != null) {
      try {
        await col.doc(_docIdFor(removed)).delete();
      } catch (_) {
        _favorites.insert(existingIndex.clamp(0, _favorites.length), removed);
        notifyListeners();
        rethrow;
      }
    }
  }

  String _docIdFor(Product product) {
    final cleanBarcode = product.barcode.trim();
    final raw = cleanBarcode.isNotEmpty
        ? cleanBarcode
        : '${product.name.trim().toLowerCase()}_${(product.brand ?? '').trim().toLowerCase()}';
    return raw
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  bool _isSameProduct(Product a, Product b) {
    final cleanA = a.barcode.trim();
    final cleanB = b.barcode.trim();
    if (cleanA.isNotEmpty && cleanB.isNotEmpty && cleanA == cleanB) {
      return true;
    }
    return a.name.trim().toLowerCase() == b.name.trim().toLowerCase() &&
        (a.brand ?? '').trim().toLowerCase() ==
            (b.brand ?? '').trim().toLowerCase();
  }
}
