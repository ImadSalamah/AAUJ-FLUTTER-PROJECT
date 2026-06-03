import 'package:flutter/material.dart';

class PatientProvider extends ChangeNotifier {
  String _uid = '';
  String _fullName = '';
  String _imageUrl = '';
  String _phone = '';
  String _email = '';
  String _idNumber = '';
  String _birthDate = '';
  String _gender = '';
  String _address = '';

  String get uid => _uid;
  String get fullName => _fullName;
  String get imageUrl => _imageUrl;
  String get phone => _phone;
  String get email => _email;
  String get idNumber => _idNumber;
  String get birthDate => _birthDate;
  String get gender => _gender;
  String get address => _address;

  void setPatientData(Map<String, dynamic> data) {
    _uid = data['uid']?.toString() ?? '';
    final firstName = data['firstName']?.toString().trim() ?? '';
    final fatherName = data['fatherName']?.toString().trim() ?? '';
    final grandfatherName = data['grandfatherName']?.toString().trim() ?? '';
    final familyName = data['familyName']?.toString().trim() ?? '';
    _fullName = [firstName, fatherName, grandfatherName, familyName].where((e) => e.isNotEmpty).join(' ');
    _imageUrl = data['image']?.toString() ?? '';
    _phone = data['phone']?.toString() ?? '';
    _email = data['email']?.toString() ?? '';
    _idNumber = data['idNumber']?.toString() ?? '';
    _birthDate = data['birthDate']?.toString() ?? '';
    _gender = data['gender']?.toString() ?? '';
    _address = data['address']?.toString() ?? '';
    notifyListeners();
  }

  void clear() {
    _uid = '';
    _fullName = '';
    _imageUrl = '';
    _phone = '';
    _email = '';
    _idNumber = '';
    _birthDate = '';
    _gender = '';
    _address = '';
    notifyListeners();
  }
}
