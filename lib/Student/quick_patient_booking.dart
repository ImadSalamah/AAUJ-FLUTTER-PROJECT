// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import 'package:dcs/config/api_config.dart';

class PrimaryExamBookingPage extends StatefulWidget {
  final String patientUid;
  final String patientName;
  final String patientIdNumber;
  const PrimaryExamBookingPage({
    super.key,
    required this.patientUid,
    required this.patientName,
    required this.patientIdNumber,
  });

  @override
  State<PrimaryExamBookingPage> createState() => _PrimaryExamBookingPageState();
}

class _PrimaryExamBookingPageState extends State<PrimaryExamBookingPage> {
  DateTime? selectedDate;
  bool isLoading = false;

  // نصوص الترجمة
  static const int _perStudentDailyLimit = 2;

  Map<String, Map<String, String>> translations = {
    'ar': {
      'appBarTitle': 'حجز موعد للفحص الأولي',
      'patientInfo': 'معلومات المريض',
      'dateSection': '1. اختيار تاريخ الحجز',
      'selectDate': 'اختر تاريخ الحجز',
      'dateSelected': 'تم اختيار التاريخ',
      'confirmBooking': 'تأكيد الحجز',
      'bookingInProgress': 'جاري الحجز...',
      'bookingSuccess': 'تم الحجز بنجاح',
      'successDialogTitle': 'تم الحجز بنجاح',
      'patientLabel': 'المريض:',
      'dateLabel': 'التاريخ:',
      'okButton': 'موافق',
      'missingFields': 'يرجى تحديد تاريخ الحجز',
      'invalidStudentYear': 'لا يمكن الحجز إلا لطلاب سنة رابعة أو خامسة',
      'settingsFailed': 'فشل في جلب إعدادات الحجز',
      'appointmentsFailed': 'فشل في جلب عدد المواعيد',
      'dayLimitReached':
          'عدد الحالات المسموح بها لطلاب السنة {year} في هذا اليوم هو {limit} فقط. يرجى اختيار يوم آخر للحجز.',
      'studentDailyLimitReached': 'يمكنك حجز مريضين فقط في نفس اليوم.',
      'fourthYear': 'رابعة',
      'fifthYear': 'خامسة',
      'studentIdError': 'تعذر تحديد هوية الطالب. يرجى تسجيل الدخول مرة أخرى.',
      'bookingFailed': 'فشل حجز الموعد',
      'bookingError': 'حدث خطأ أثناء حجز الموعد:',
      'bookingNote': 'تنبيه: من الساعة 12 منتصف الليل تفتح الحجوزات لليومين التاليين. الجمعة والسبت معطلة.',
    },
    'en': {
      'appBarTitle': 'Primary Exam Booking',
      'patientInfo': 'Patient Information',
      'dateSection': '1. Select Booking Date',
      'selectDate': 'Select Booking Date',
      'dateSelected': 'Date selected',
      'confirmBooking': 'Confirm Booking',
      'bookingInProgress': 'Booking in progress...',
      'bookingSuccess': 'Booking completed successfully',
      'successDialogTitle': 'Booking Successful',
      'patientLabel': 'Patient:',
      'dateLabel': 'Date:',
      'okButton': 'OK',
      'missingFields': 'Please select a booking date',
      'invalidStudentYear':
          'Booking is only allowed for 4th or 5th year students',
      'settingsFailed': 'Failed to fetch booking settings',
      'appointmentsFailed': 'Failed to fetch appointments count',
      'dayLimitReached':
          'The maximum number of cases allowed for {year} year students on this day is {limit} only. Please choose another day for booking.',
      'studentDailyLimitReached':
          'You can only book two patients on the same day.',
      'fourthYear': 'fourth',
      'fifthYear': 'fifth',
      'studentIdError': 'Unable to identify student. Please log in again.',
      'bookingFailed': 'Failed to book appointment',
      'bookingError': 'Error occurred while booking appointment:',
      'bookingNote': 'Note: From 12:00 midnight, bookings open for the next two days. Friday and Saturday are disabled.',
    },
  };

  String _getText(String key, String language) {
    return translations[language]?[key] ?? key;
  }

  String _getLanguage({bool listen = false}) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: listen);
    return languageProvider.isEnglish ? 'en' : 'ar';
  }

  String _getTranslatedText(String key, {bool listen = false}) {
    final language = _getLanguage(listen: listen);
    return _getText(key, language);
  }

  Future<void> _pickDate() async {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    final now = DateTime.now();
    // نافذة الحجز: من الساعة 12 منتصف الليل (00:00)، تفتح لنفس اليوم + اليوم التالي
    // يعني: من الساعة 12 الليل، اليوم الحالي متاح + اليوم التالي
    debugPrint('⏰ Current time: ${now.hour}:${now.minute}');

    // حساب أول تاريخ متاح (تجنب أيام البسكر: الجمعة والسبت)
    // أول تاريخ متاح = اليوم الحالي (إذا لم يكن يوم بسكر)
    DateTime firstAvailableDate = DateTime(now.year, now.month, now.day);
    
    // تخطي أيام البسكر (الجمعة = 5، السبت = 6)
    while (firstAvailableDate.weekday == 5 || firstAvailableDate.weekday == 6) {
      debugPrint('⭕ Skipping break day: ${firstAvailableDate.toString()} (${_getWeekdayName(firstAvailableDate.weekday)})');
      firstAvailableDate = firstAvailableDate.add(const Duration(days: 1));
    }
    
    debugPrint('✅ First available date: ${firstAvailableDate.toString()}');
    
    // ✅ آخر تاريخ متاح = أول تاريخ متاح + يوم واحد (البيومين المتاحين)
    DateTime lastAvailableDate = firstAvailableDate.add(const Duration(days: 1));
    
    // تخطي أيام البسكر للتاريخ الأخير أيضاً
    while (lastAvailableDate.weekday == 5 || lastAvailableDate.weekday == 6) {
      debugPrint('⭕ Skipping break day for last date: ${lastAvailableDate.toString()} (${_getWeekdayName(lastAvailableDate.weekday)})');
      lastAvailableDate = lastAvailableDate.add(const Duration(days: 1));
    }
    
    debugPrint('✅ Last available date: ${lastAvailableDate.toString()}');
    
    final initialDate = (selectedDate != null &&
            !selectedDate!.isBefore(firstAvailableDate) &&
            !selectedDate!.isAfter(lastAvailableDate))
        ? DateTime(
            selectedDate!.year,
            selectedDate!.month,
            selectedDate!.day,
          )
        : firstAvailableDate;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstAvailableDate,
      lastDate: lastAvailableDate,
      selectableDayPredicate: (DateTime date) {
        // ❌ تعطيل أيام البسكر
        if (date.weekday == 5 || date.weekday == 6) {
          debugPrint('🔒 Disabled break day: ${date.toString()}');
          return false;
        }
        return true;
      },
      locale:
          languageProvider.isEnglish ? const Locale('en') : const Locale('ar'),
    );
    if (picked != null) {
      setState(() {
        selectedDate = picked;
      });
    }
  }
  
  // ✅ دالة مساعدة: الحصول على اسم اليوم
  String _getWeekdayName(int weekday) {
    const names = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return names[(weekday - 1) % 7];
  }

  // ✅ دالة جديدة: جلب معلومات الطالب (السنة الدراسية)
  Future<Map<String, dynamic>?> _getStudentInfo(String studentId) async {
    try {
      final studentInfoUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/students/$studentId');
      final response = await http.get(studentInfoUrl);

      if (response.statusCode == 200) {
        final studentData = json.decode(response.body);
        return studentData;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  // ✅ دالة جديدة: جلب عدد التسجيلات لطلاب نفس السنة في اليوم المحدد
  Future<int> _getAppointmentsCountByYearAndDate(
      int studyYear, DateTime date) async {
    try {
      final String dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

      // استخدام الـ endpoint الجديد مباشرة
      final countUrl = Uri.parse(
          '${ApiConfig.baseUrl}/API/appointments/count-by-year?date=$dateStr&studyYear=$studyYear');
      final response = await http.get(countUrl);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final int count = data['count'] ?? 0;
        return count;
      } else if (response.statusCode == 400) {
        return 0;
      } else if (response.statusCode == 404) {
        return 0;
      } else {
        return 0;
      }
    } catch (e) {
      return 0;
    }
  }

  // ✅ دالة للتحقق من إمكانية التسجيل حسب السنة الدراسية
  Future<bool> _canStudentBookOnDay(String studentId, DateTime date,
      int fourthYearLimit, int fifthYearLimit) async {
    try {
      // 1️⃣ جلب معلومات الطالب (السنة الدراسية)
      final studentInfo = await _getStudentInfo(studentId);
      if (studentInfo == null) {
        return false;
      }

      // 2️⃣ استخراج السنة الدراسية (STUDY_YEAR)
      int? studyYear = studentInfo['STUDY_YEAR'] ?? studentInfo['studyYear'];

      if (studyYear == null) {
        return false;
      }

      // 3️⃣ تحديد الحد المسموح حسب السنة
      int maxAllowed = studyYear == 4
          ? fourthYearLimit
          : studyYear == 5
              ? fifthYearLimit
              : 0;

      // 4️⃣ جلب عدد التسجيلات لطلاب نفس السنة في هذا اليوم
      final currentCount =
          await _getAppointmentsCountByYearAndDate(studyYear, date);
      if (currentCount >= maxAllowed) {
        return false;
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<int> _getStudentAppointmentsCountOnDate(
      String studentId, DateTime targetDate) async {
    try {
      final String dateStr =
          '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';

      // استخدام الـ endpoint اللي بينقل عدد تسجيلات الطالب ذاتو
      final countUrl = Uri.parse(
          '${ApiConfig.baseUrl}/API/appointments/count-by-student?date=$dateStr&studentId=$studentId');
      
      debugPrint('📤 Calling: $countUrl');
      final response = await http.get(countUrl);
      debugPrint('📥 Response Status: ${response.statusCode}');
      debugPrint('📥 Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final int count = data['count'] ?? 0;
        debugPrint('✅ Student appointments on $dateStr: $count');
        return count;
      } else {
        debugPrint('⚠️ Failed to get count: Status ${response.statusCode}');
        return 0;
      }
    } catch (e) {
      debugPrint('❌ Error in _getStudentAppointmentsCountOnDate: $e');
      return 0;
    }
  }

  Future<void> _bookAppointment() async {
    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getTranslatedText('missingFields'))),
      );
      return;
    }

    // ✅ التحقق من التاريخ قبل الحجز
    final now = DateTime.now();
    final selectedDay = DateTime(selectedDate!.year, selectedDate!.month, selectedDate!.day);

    debugPrint('═══════════════════════════════════════════');
    debugPrint('🕐 Booking Date Check:');
    debugPrint('   Current Date: ${DateTime(now.year, now.month, now.day)}');
    debugPrint('   Selected Date: $selectedDay');
    debugPrint('   Selected Weekday: ${_getWeekdayName(selectedDate!.weekday)}');
    debugPrint('═══════════════════════════════════════════');

    // ❌ تحقق من أن اليوم ليس يوم بسكر
    if (selectedDate!.weekday == 5 || selectedDate!.weekday == 6) {
      debugPrint('❌ Selected date is a break day!');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ لا يمكن الحجز يوم ${_getWeekdayName(selectedDate!.weekday)} (يوم بسكر)'),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }
    // ✅ التاريخ معتمد من date picker، وهو يضمن أنه من الغد (أو بعده)

    setState(() {
      isLoading = true;
    });

    try {
      int studentYear = 4;
      int maxPerDay = 2;

      if (studentYear != 4 && studentYear != 5) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getTranslatedText('invalidStudentYear'))),
        );
        return;
      }

      // ✅ جلب الـ STUDENT_UNIVERSITY_ID الحقيقي من قاعدة البيانات
      final String? studentId =
          Provider.of<LanguageProvider>(context, listen: false).currentUserId;
      String? universityId;
      int? studyYear;

      if (studentId != null && studentId.isNotEmpty) {
        try {
          final studentInfo = await _getStudentInfo(studentId);

          if (studentInfo != null) {
            universityId = studentInfo['STUDENT_UNIVERSITY_ID'] ??
                studentInfo['student_university_id'] ??
                studentInfo['universityId'];
            studyYear = studentInfo['STUDY_YEAR'] ?? studentInfo['studyYear'];
          }
        } catch (_) {}
      }

      // استخدام القيمة الافتراضية إذا فشل الجلب
      // Fetch booking settings
      final bookingSettingsUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/bookingSettings');
      final bookingSettingsResponse = await http.get(bookingSettingsUrl);
      if (bookingSettingsResponse.statusCode != 200) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getTranslatedText('settingsFailed'))),
        );
        return;
      }

      final bookingSettings = json.decode(bookingSettingsResponse.body);
      final int fourthYearLimit = bookingSettings['fourthYearLimit'] ?? 0;
      final int fifthYearLimit = bookingSettings['fifthYearLimit'] ?? 0;

      // Determine the student's year from fetched student info
      if (studyYear != null) {
        studentYear = studyYear;
      } else {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getTranslatedText('studentIdError'))),
        );
        return;
      }

      maxPerDay = studentYear == 4 ? fourthYearLimit : fifthYearLimit;

      // ✅ جديد: التحقق من عدد تسجيلات الطلاب من نفس السنة في هذا اليوم
      if (studentId != null && studentId.isNotEmpty) {
        final canBook = await _canStudentBookOnDay(
            studentId, selectedDate!, fourthYearLimit, fifthYearLimit);

        if (!canBook) {
          setState(() {
            isLoading = false;
          });
          String yearText = studentYear == 4
              ? _getTranslatedText('fourthYear')
              : _getTranslatedText('fifthYear');
          String message = _getTranslatedText('dayLimitReached')
              .replaceAll('{year}', yearText)
              .replaceAll('{limit}', maxPerDay.toString());

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(seconds: 4),
            ),
          );
          return;
        }

        final studentDailyCount =
            await _getStudentAppointmentsCountOnDate(studentId, selectedDate!);
        
        debugPrint('═══════════════════════════════════════════');
        debugPrint('📅 Student Daily Limit Check:');
        debugPrint('   Student ID: $studentId');
        debugPrint('   Selected Date: ${selectedDate!.toString()}');
        debugPrint('   Current Appointments: $studentDailyCount');
        debugPrint('   Daily Limit: $_perStudentDailyLimit');
        debugPrint('   Can Book: ${studentDailyCount < _perStudentDailyLimit}');
        debugPrint('═══════════════════════════════════════════');
        
        if (studentDailyCount >= _perStudentDailyLimit) {
          setState(() {
            isLoading = false;
          });
          debugPrint('❌ Student reached daily limit! ($studentDailyCount >= $_perStudentDailyLimit)');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_getTranslatedText('studentDailyLimitReached')),
              duration: const Duration(seconds: 4),
            ),
          );
          return;
        }
        debugPrint('✅ Student can book more appointments ($studentDailyCount < $_perStudentDailyLimit)');
      } else {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getTranslatedText('studentIdError'))),
        );
        return;
      }

      if (studentId.isEmpty) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_getTranslatedText('studentIdError'))),
        );
        return;
      }

      // ✅ Create appointment مع البيانات المحدثة (بدون الحقول المحذوفة)
      final appointment = {
        'appointment_date': selectedDate!.toIso8601String(),
        'start_time': '8:00 AM',
        'end_time': '4:00 PM',
        'student_id': studentId,
        'patient_name': widget.patientName,
        'patient_id_number': widget.patientIdNumber,
        'student_university_id': universityId,
        'status': 'pending',
      };

      final apptUrl = Uri.parse('${ApiConfig.baseUrl}/API/appointments');
      final apptResponse = await http.post(apptUrl,
          body: json.encode(appointment),
          headers: {'Content-Type': 'application/json'});

      if (apptResponse.statusCode != 201) {
        // Try to show server-provided message if available
        String serverMessage = _getTranslatedText('bookingFailed');
        try {
          final respData = json.decode(apptResponse.body);
          if (respData is Map) {
            serverMessage =
                respData['message'] ?? respData['error'] ?? serverMessage;
          }
        } catch (e) {
          // ignore JSON parse errors
        }
        throw Exception(serverMessage);
      }

      setState(() {
        isLoading = false;
      });
      if (!mounted) return;

      // Show success dialog
      _showSuccessDialog();
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_getTranslatedText('bookingError')} $e')),
      );
    }
  }

  void _showSuccessDialog() {
    final isArabic = _getLanguage(listen: false) == 'ar';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            mainAxisAlignment:
                isArabic ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!isArabic)
                Icon(Icons.check_circle, color: Colors.green, size: 28),
              if (!isArabic) SizedBox(width: 10),
              Text(_getTranslatedText('successDialogTitle'),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              if (isArabic) SizedBox(width: 10),
              if (isArabic)
                Icon(Icons.check_circle, color: Colors.green, size: 28),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                isArabic ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(_getTranslatedText('patientLabel')),
              SizedBox(height: 8),
              Text(widget.patientName,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              SizedBox(height: 5),
              Text(
                  '${_getTranslatedText('dateLabel')} ${selectedDate!.year}/${selectedDate!.month}/${selectedDate!.day}'),
              SizedBox(height: 12),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                // أولاً: إغلاق الـ dialog
                Navigator.of(context).pop();
                // ثانياً: العودة لصفحة المرضى
                if (mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: Text(_getTranslatedText('okButton'),
                  style: TextStyle(fontSize: 16)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLanguage = _getLanguage(listen: true);
    final isArabic = currentLanguage == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(_getTranslatedText('appBarTitle')),
        backgroundColor: const Color(0xFF2A7A94),
        centerTitle: true,
        elevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 5,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Patient Info Section
                    Row(
                      children: [
                        if (!isArabic)
                          const Icon(Icons.person, color: Color(0xFF2A7A94)),
                        if (!isArabic) const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.patientName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 18),
                            textAlign:
                                isArabic ? TextAlign.right : TextAlign.left,
                          ),
                        ),
                        if (isArabic) const SizedBox(width: 8),
                        if (isArabic)
                          const Icon(Icons.person, color: Color(0xFF2A7A94)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (!isArabic)
                          const Icon(Icons.credit_card, color: Colors.grey),
                        if (!isArabic) const SizedBox(width: 8),
                        Text(widget.patientIdNumber,
                            style: const TextStyle(fontSize: 16)),
                        if (isArabic) const SizedBox(width: 8),
                        if (isArabic)
                          const Icon(Icons.credit_card, color: Colors.grey),
                      ],
                    ),
                    const Divider(height: 32, thickness: 1.2),

                    const Divider(height: 32, thickness: 1.2),

                    // Date Selection Section
                    Text(
                      _getTranslatedText('dateSection'),
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[900],
                          fontSize: 16),
                      textAlign: isArabic ? TextAlign.right : TextAlign.left,
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      icon:
                          const Icon(Icons.calendar_today, color: Colors.white),
                      label: Text(
                        selectedDate == null
                            ? _getTranslatedText('selectDate')
                            : '${selectedDate!.year}/${selectedDate!.month}/${selectedDate!.day}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedDate == null
                            ? Color(0xFF2A7A94)
                            : Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _pickDate,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      // عرض الملاحظة دائماً بالعربية حسب المطلوب
                      translations['ar']?['bookingNote'] ?? _getTranslatedText('bookingNote'),
                      style: TextStyle(
                          color: Colors.grey[700], fontSize: 13),
                      textAlign: isArabic ? TextAlign.right : TextAlign.left,
                    ),
                    if (selectedDate != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.event_available,
                              color: Colors.green, size: 18),
                          SizedBox(width: 5),
                          Text(
                            _getTranslatedText('dateSelected'),
                            style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 32),

                    // Book Button
                    ElevatedButton.icon(
                      icon: isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5),
                            )
                          : const Icon(Icons.check_circle, color: Colors.white),
                      onPressed: (selectedDate != null && !isLoading)
                          ? _bookAppointment
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: (selectedDate != null)
                            ? const Color(0xFF2A7A94)
                            : Colors.grey,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        textStyle: const TextStyle(fontSize: 18),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      label: isLoading
                          ? Text(_getTranslatedText('bookingInProgress'),
                              style: TextStyle(color: Colors.white))
                          : Text(_getTranslatedText('confirmBooking'),
                              style: TextStyle(color: Colors.white)),
                    ),

                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
