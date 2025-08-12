import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class FirebaseSvc {
  FirebaseSvc._();
  static final FirebaseSvc I = FirebaseSvc._();

  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;

  String get uid => _auth.currentUser!.uid;

  // Rooms
  Stream<QuerySnapshot<Map<String, dynamic>>> myRoomsStream() {
    return _db
        .collection('users')
        .doc(uid)
        .collection('rooms')
        .orderBy('joinedAt', descending: true)
        .snapshots();
  }

  Future<String> createRoom(String name) async {
    final code = _code(6);
    final roomRef = await _db.collection('rooms').add({
      'name': name,
      'code': code,
      'ownerUid': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db
        .collection('rooms')
        .doc(roomRef.id)
        .collection('members')
        .doc(uid)
        .set({'joinedAt': FieldValue.serverTimestamp()});
    await _db
        .collection('users')
        .doc(uid)
        .collection('rooms')
        .doc(roomRef.id)
        .set({
      'name': name,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    return roomRef.id;
  }

  Future<String?> joinRoomByCode(String code) async {
    final q = await _db
        .collection('rooms')
        .where('code', isEqualTo: code)
        .limit(1)
        .get();
    if (q.docs.isEmpty) return null;
    final room = q.docs.first;
    await _db
        .collection('rooms')
        .doc(room.id)
        .collection('members')
        .doc(uid)
        .set({'joinedAt': FieldValue.serverTimestamp()});
    await _db
        .collection('users')
        .doc(uid)
        .collection('rooms')
        .doc(room.id)
        .set({'name': room['name'], 'joinedAt': FieldValue.serverTimestamp()});
    return room.id;
  }

  // Expenses
  Stream<QuerySnapshot<Map<String, dynamic>>> monthlyExpensesStream(
      String roomId, DateTime start, DateTime end) {
    return _db
        .collection('rooms')
        .doc(roomId)
        .collection('expenses')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('createdAt', isLessThan: Timestamp.fromDate(end))
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> deleteExpense(String roomId, String expenseId) {
    return _db
        .collection('rooms')
        .doc(roomId)
        .collection('expenses')
        .doc(expenseId)
        .delete();
  }

  Future<void> addExpense({
    required String roomId,
    required String title,
    required double amount,
    required String category,
    XFile? image,
    String? notes,
  }) async {
    String? imageB64;
    if (image != null) {
      // Keep image small for Firestore limit
      final bytes = await image.readAsBytes();
      imageB64 = base64Encode(bytes);
    }

    await _db.collection('rooms').doc(roomId).collection('expenses').add({
      'title': title,
      'amount': amount,
      'category': category,
      'payerUid': uid,
      'createdAt': FieldValue.serverTimestamp(),
      'notes': notes ?? '',
      'imageB64': imageB64,
    });
  }

  // Budgets
  Stream<QuerySnapshot<Map<String, dynamic>>> budgetsStream(String roomId) {
    return _db
        .collection('rooms')
        .doc(roomId)
        .collection('budgets')
        .snapshots();
  }

  Future<void> setBudget(String roomId, String category, double limit) async {
    await _db
        .collection('rooms')
        .doc(roomId)
        .collection('budgets')
        .doc(category)
        .set({
      'limit': limit,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  String _code(int len) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    return List.generate(len, (_) => chars[rnd.nextInt(chars.length)]).join();
  }
}
