import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'providers/language_provider.dart';
import 'providers/secretary_provider.dart';

import 'startup_router.dart';
import 'dashboard/doctor_dashboard.dart';
import 'dashboard/nurse_dashboard.dart';
import 'dashboard/security_dashboard.dart';
import 'dashboard/secretary_dashboard.dart';
import 'dashboard/student_dashboard.dart';
import 'dashboard/admin_dashboard.dart';
import 'dashboard/radiology_dashboard.dart';
import 'auth_service.dart';
import 'services/token_forbidden_notifier.dart';

// Secretary Pages
import 'Secretry/account_approv.dart';
import 'Secretry/add_patient_page.dart';
import 'Secretry/all_patients_page.dart';
import 'Secretry/edit_patient_page.dart';
import 'Shared/waiting_list_page.dart';
import 'Admin/booking_settings_page.dart';

// Doctor Pages
import 'Doctor/examined_patients_page.dart' as doctor;
import 'Doctor/assign_patients_to_student_page.dart';
import 'Doctor/prescription_page.dart' as doctor_prescription;
import 'Doctor/cbct_approvals_page.dart';
import 'Doctor/doctor_xray_request_page.dart';
import 'Doctor/initial_examination.dart';

// Student Pages
import 'Student/examined_patients_page.dart' as student;
import 'Student/student_add_patient_page.dart';
import 'Student/student_pending_patients_page.dart';
import 'Student/quick_patient_booking.dart';
import 'Student/student_appointments_page.dart';
import 'Student/student_xray_upload_page.dart';

// Admin Pages
import 'Admin/examined_patients_page.dart' as admin;
import 'Admin/admin_prescription_page.dart' as admin_prescription;
import 'Admin/add_user_page.dart';
import 'Admin/assign_patients_admin_page.dart';
import 'Admin/add_student.dart';
import 'Admin/admin_xray_request_page.dart';
import 'Admin/edit_user_page.dart';

// Nurse Pages
import 'nurse/examined_patients_page.dart' as nurse;

// Radiology Pages
import 'radiology/radiology_report_page.dart';
import 'radiology/xray_request_list_page.dart';

// Security Pages
import 'security/security_appointments_page.dart';
import 'security/search_patient_security.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// الـ routes الوحيدة اللي بنحفظها — dashboards فقط
/// عشان لما يصير reload يرجع على الداشبورد مش على sub-page بدون arguments
const _savableDashboardRoutes = {
  '/student-dashboard',
  '/doctor-dashboard',
  '/secretary-dashboard',
  '/nurse-dashboard',
  '/security-dashboard',
  '/admin-dashboard',
  '/radiology-dashboard',
  '/patient-dashboard',
};

/// NavigatorObserver لحفظ آخر dashboard route فقط
class RouteObserverLogger extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) {
    super.didPush(route, previousRoute);
    _saveRoute(route);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute != null) {
      _saveRoute(newRoute);
    }
  }

  void _saveRoute(Route route) {
    final name = route.settings.name;
    // ✅ احفظ بس الـ dashboard routes — Sub-pages تتجاهل
    if (name != null && _savableDashboardRoutes.contains(name)) {
      AuthService.saveLastRoute(name);
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => SecretaryProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    tokenForbiddenNotifier.addListener(_handleTokenForbidden);
  }

  @override
  void dispose() {
    tokenForbiddenNotifier.removeListener(_handleTokenForbidden);
    super.dispose();
  }

  Future<void> _handleTokenForbidden() async {
    await AuthService.logout();
    if (!mounted) return;
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const StartupRouter()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);

    return MaterialApp(
      title: 'DC_AAUP',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      navigatorObservers: [RouteObserverLogger()],
      onGenerateRoute: _onGenerateRoute,
      onUnknownRoute: (routeSettings) => MaterialPageRoute(
        builder: (_) => const StartupRouter(),
      ),
      locale: languageProvider.currentLocale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const StartupRouter(),
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    // ✅ احفظ بس لو dashboard route — نفس منطق RouteObserverLogger
    if (settings.name != null &&
        _savableDashboardRoutes.contains(settings.name)) {
      AuthService.saveLastRoute(settings.name!);
    }

    switch (settings.name) {
      // ─── Main Dashboards ───────────────────────────────────────────────
      case '/student-dashboard':
        return MaterialPageRoute(builder: (_) => const StudentDashboard());
      case '/doctor-dashboard':
        return MaterialPageRoute(builder: (_) => const SupervisorDashboard());
      case '/secretary-dashboard':
        return MaterialPageRoute(builder: (_) => const SecretaryDashboard());
      case '/nurse-dashboard':
        return MaterialPageRoute(builder: (_) => const NurseDashboard());
      case '/security-dashboard':
        return MaterialPageRoute(builder: (_) => const SecurityDashboard());
      case '/admin-dashboard':
        return MaterialPageRoute(builder: (_) => const AdminDashboard());
      case '/radiology-dashboard':
        return MaterialPageRoute(builder: (_) => const RadiologyDashboard());

      // ─── Secretary Sub Pages ───────────────────────────────────────────
      case '/secretary/account-approvals':
        return MaterialPageRoute(builder: (_) => const AccountApprovalPage());
      case '/secretary/add-patient':
        return MaterialPageRoute(builder: (_) => const AddPatientPage());
      case '/secretary/edit-patient':
        final args = settings.arguments as Map<String, dynamic>?;
        if (args != null) {
          return MaterialPageRoute(
            builder: (_) => EditPatientPage(
              patient: args['patient'] as Map<String, dynamic>? ?? {},
            ),
          );
        }
        return null;
      case '/secretary/patient-files':
        return MaterialPageRoute(
          builder: (_) => PatientFilesPage(
            userRole: (settings.arguments as Map<String, dynamic>?)
                    ?['userRole'] as String? ??
                'secretary',
          ),
        );
      case '/secretary/waiting-list':
        return MaterialPageRoute(
          builder: (_) => WaitingListPage(
            userRole: (settings.arguments as Map<String, dynamic>?)
                    ?['userRole'] as String? ??
                'secretary',
          ),
        );
      case '/secretary/booking-schedule':
        return MaterialPageRoute(builder: (_) => const BookingSettingsPage());

      // ─── Doctor Sub Pages ──────────────────────────────────────────────
      case '/doctor/examined-patients':
        return MaterialPageRoute(
            builder: (_) => const doctor.DoctorExaminedPatientsPage());
      case '/doctor/initial-examination':
        return MaterialPageRoute(
          builder: (_) => InitialExamination(
            doctorId: (settings.arguments as Map<String, dynamic>?)
                    ?['doctorId'] as String? ??
                '',
            patientId: (settings.arguments as Map<String, dynamic>?)
                    ?['patientId'] as String? ??
                '',
            patientData: (settings.arguments as Map<String, dynamic>?)
                ?['patientData'] as Map<String, dynamic>?,
            age: (settings.arguments as Map<String, dynamic>?)?['age'] as int?,
            examinationData: (settings.arguments as Map<String, dynamic>?)
                ?['examinationData'] as Map<String, dynamic>?,
            isEditMode: (settings.arguments as Map<String, dynamic>?)
                    ?['isEditMode'] as bool? ??
                false,
            existingExamId: (settings.arguments as Map<String, dynamic>?)
                ?['existingExamId'] as String?,
          ),
        );
      //  case '/doctor/edit-examination':
      //     final args = settings.arguments as Map<String, dynamic>?;
      //     if (args != null) {
      //       return MaterialPageRoute(
      //         builder: (_) => EditExaminationPage(
      //           examId: args['examId'] as String? ?? '',
      //           examinationData: args['examinationData'] as Map<String, dynamic>? ?? {},
      //           patientData: args['patientData'] as Map<String, dynamic>? ?? {},
      //           doctorId: args['doctorId'] as String? ?? '',
      //         ),
      //       );
      //     }
      //     return null;
      case '/doctor/assign-patients':
        return MaterialPageRoute(
            builder: (_) => const AssignPatientsToStudentPage());
      case '/doctor/prescription':
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => doctor_prescription.PrescriptionPage(
            uid: args?['uid'] as String? ?? '',
          ),
        );
      case '/doctor/cbct-approvals':
        return MaterialPageRoute(builder: (_) => const CbctApprovalsPage());
      case '/doctor/xray-request':
        return MaterialPageRoute(
            builder: (_) => const DoctorXrayRequestPage());

      // ─── Student Sub Pages ─────────────────────────────────────────────
      case '/student/examined-patients':
        return MaterialPageRoute(
            builder: (_) => const student.StudentExaminedPatientsPage());
      case '/student/add-patient':
        return MaterialPageRoute(
            builder: (_) => const StudentAddPatientPage());
      case '/student/pending-patients':
        return MaterialPageRoute(
            builder: (_) => const StudentPendingPatientsPage());
      case '/student/quick-booking':
        final args = settings.arguments as Map<String, dynamic>?;
        if (args != null && args['patientUid'] != null) {
          return MaterialPageRoute(
            builder: (_) => PrimaryExamBookingPage(
              patientUid: args['patientUid'] as String? ?? '',
              patientName: args['patientName'] as String? ?? '',
              patientIdNumber: args['patientIdNumber'] as String? ?? '',
            ),
          );
        }
        return null;
      case '/student/appointments':
        return MaterialPageRoute(
            builder: (_) => const StudentAppointmentsPage());
      case '/student/xray-upload':
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => StudentXrayUploadPage(
            studentId: args?['studentId'] as String? ?? '',
            studentName: args?['studentName'] as String?,
            studentImageUrl: args?['studentImageUrl'] as String?,
          ),
        );

      // ─── Admin Sub Pages ───────────────────────────────────────────────
      case '/admin/examined-patients':
        return MaterialPageRoute(
            builder: (_) => const admin.AdminExaminedPatientsPage());
      case '/admin/prescription':
        return MaterialPageRoute(
            builder: (_) =>
                const admin_prescription.AdminPrescriptionPage());
      case '/admin/add-user':
        return MaterialPageRoute(
          builder: (_) => AddUserPage(
            allUsers: (settings.arguments as Map<String, dynamic>?)
                    ?['allUsers'] as List<Map<String, dynamic>>? ??
                [],
            translate: (BuildContext context, String key) => key,
            onLogout: () {},
          ),
        );
      case '/admin/assign-patients':
        return MaterialPageRoute(
            builder: (_) => const AssignPatientsAdminPage());
      case '/admin/add-student':
        return MaterialPageRoute(
            builder: (_) => const AddDentalStudentPage(allUsers: []));
      case '/admin/xray-request':
        return MaterialPageRoute(
            builder: (_) => const AdminXrayRequestPage());
      case '/admin/edit-user':
        final args = settings.arguments as Map<String, dynamic>?;
        if (args != null) {
          return MaterialPageRoute(
            builder: (_) => EditUserPage(
              user: args['user'] as Map<String, dynamic>? ?? {},
              usersList:
                  args['usersList'] as List<Map<String, dynamic>>? ?? [],
              userName: args['userName'] as String?,
              userImageUrl: args['userImageUrl'] as String?,
            ),
          );
        }
        return null;
      case '/admin/booking-settings':
        return MaterialPageRoute(builder: (_) => const BookingSettingsPage());

      // ─── Nurse Sub Pages ───────────────────────────────────────────────
      case '/nurse/examined-patients':
        return MaterialPageRoute(
            builder: (_) => const nurse.NurseExaminedPatientsPage());

      // ─── Radiology Sub Pages ───────────────────────────────────────────
      case '/radiology/reports':
        return MaterialPageRoute(builder: (_) => const RadiologyReportPage());
      case '/radiology/xray-requests':
        return MaterialPageRoute(
            builder: (_) => const XrayRequestListPage());

      // ─── Security Sub Pages ────────────────────────────────────────────
      case '/security/appointments':
        return MaterialPageRoute(
            builder: (_) => const SecurityAppointmentsPage());
      case '/security/search-patient':
        return MaterialPageRoute(
            builder: (_) => const SearchPatientSecurityPage());

      default:
        return null;
    }
  }
}