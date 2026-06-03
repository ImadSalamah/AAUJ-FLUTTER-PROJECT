String extractFullName(Map<String, dynamic> user) {
  final fullName = user['FULL_NAME'] ?? user['fullName'] ?? user['NAME'] ?? user['name'];
  if (fullName != null) return fullName.toString().trim();
  
  // Build from database fields if full name not available (4-part name: first, father, grandfather, family)
  final firstName = (user['FIRSTNAME'] ?? user['FIRST_NAME'] ?? '').toString().trim();
  final fatherName = (user['FATHERNAME'] ?? user['FATHER_NAME'] ?? '').toString().trim();
  final grandfatherName = (user['GRANDFATHERNAME'] ?? user['GRANDFATHER_NAME'] ?? '').toString().trim();
  final familyName = (user['FAMILYNAME'] ?? user['FAMILY_NAME'] ?? '').toString().trim();
  
  return [firstName, fatherName, grandfatherName, familyName]
      .where((name) => name.isNotEmpty)
      .join(' ')
      .trim();
}

String extractFirstName(Map<String, dynamic> user) {
  final firstName = user['FIRST_NAME']?.toString().trim();
  if (firstName != null && firstName.isNotEmpty) return firstName;

  final fullName = extractFullName(user);
  if (fullName.isEmpty) {
    final username = user['USERNAME']?.toString().trim() ?? '';
    if (username.isNotEmpty) {
      return username.split(RegExp(r'\s+')).first;
    }
    return '';
  }

  final parts = fullName.split(RegExp(r'\s+'));
  return parts.isNotEmpty ? parts.first : fullName;
}

int extractIsDean(Map<String, dynamic> user) {
  final isDean = user['IS_DEAN'] ?? user['isDean'];
  if (isDean == null) return 0;
  if (isDean is bool) return isDean ? 1 : 0;
  return int.tryParse(isDean.toString()) ?? 0;
}
