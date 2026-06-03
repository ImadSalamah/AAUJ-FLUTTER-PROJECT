import 'package:flutter/material.dart';

class SecretaryProvider extends ChangeNotifier {
  String uid = '';
  String fullName = '';
  String imageUrl = '';
  String email = '';
  String phone = '';

  void setSecretaryData(Map<String, dynamic> data) {
    uid = data['uid'] ?? '';
    fullName = data['fullName'] ?? '';
    imageUrl = data['image'] ?? '';
    email = data['email'] ?? '';
    phone = data['phone'] ?? '';
    notifyListeners();
  }

  void clear() {
    uid = '';
    fullName = '';
    imageUrl = '';
    email = '';
    phone = '';
    notifyListeners();
  }
}
