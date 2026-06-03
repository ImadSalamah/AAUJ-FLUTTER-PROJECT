import 'package:flutter/material.dart';

class SearchPatientSecurityPage extends StatelessWidget {
  const SearchPatientSecurityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('البحث عن مريض'),
        backgroundColor: const Color(0xFF2A7A94),
      ),
      body: const Center(
        child: Text('واجهة البحث عن المريض قيد التطوير'),
      ),
    );
  }
}
