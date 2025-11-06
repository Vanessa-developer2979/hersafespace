import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirebaseService {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  Stream<QuerySnapshot> getMessages() =>
      _firestore.collection('chats').orderBy('time').snapshots();

  Future<void> sendMessage(String text) async {
    await _firestore.collection('chats').add({
      'text': text,
      'sender': _auth.currentUser?.email ?? 'Anonymous',
      'time': FieldValue.serverTimestamp(),
    });
  }
}
