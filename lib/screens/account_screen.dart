import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/firestore_sync_service.dart';
import '../widgets/custom_app_bar.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _authService = AuthService();
  final _syncService = FirestoreSyncService();
  bool _isWorking = false;
  DateTime? _lastSyncedAt;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final lastSyncedAt = Hive.box('settings').get('last_cloud_sync_at');
    if (lastSyncedAt is String) {
      _lastSyncedAt = DateTime.tryParse(lastSyncedAt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;
    final firebaseAvailable = AuthService.isFirebaseInitialized;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomWosoolAppBar(
        title: "الحساب والمزامنة",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSyncStatusCard(user, firebaseAvailable),
            const SizedBox(height: 12),
            if (!firebaseAvailable || user == null)
              _buildLocalOnlyCard(firebaseAvailable)
            else
              _buildAccountCard(user),
            const SizedBox(height: 16),
            if (firebaseAvailable && user == null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isWorking ? null : _signInWithGoogle,
                  icon: const Icon(Icons.login),
                  label: const Text("تسجيل الدخول بحساب Google"),
                ),
              ),
            if (user != null) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isWorking ? null : _syncAttendance,
                  icon: _isWorking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  label: const Text("مزامنة سجلات الحضور الآن"),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isWorking ? null : _showRestoreConfirmation,
                  icon: _isWorking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_download),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade700,
                    foregroundColor: Colors.white,
                  ),
                  label: const Text("استعادة النسخة الاحتياطية"),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isWorking ? null : _signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text("تسجيل الخروج"),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  "بياناتك محفوظة على هذا الجهاز وتعمل بدون إنترنت. تسجيل "
                  "الدخول والمزامنة اختياريان ويحتاجان إلى اتصال بالإنترنت.",
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncStatusCard(User? user, bool firebaseAvailable) {
    final status = _isWorking
        ? "جارٍ تنفيذ العملية..."
        : _statusMessage ??
            (!firebaseAvailable
                ? "وضع محلي فقط"
                : user == null
                    ? "غير مسجل الدخول"
                    : _lastSyncedAt == null
                        ? "جاهز للمزامنة اليدوية"
                        : "آخر مزامنة ناجحة: ${_formatDate(_lastSyncedAt!)}");

    return Card(
      child: ListTile(
        leading: Icon(
          user != null ? Icons.cloud_done : Icons.cloud_off,
          color: user != null ? Colors.green : Colors.blueGrey,
        ),
        title: const Text("حالة المزامنة"),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(status),
            if (_lastSyncedAt != null)
              Text("آخر مزامنة: ${_formatDate(_lastSyncedAt!)}"),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalOnlyCard(bool firebaseAvailable) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.storage, color: Colors.orange),
        title: const Text("وضع محلي فقط"),
        subtitle: Text(
          firebaseAvailable
              ? "لم يتم تسجيل الدخول. يمكنك متابعة العمل وحفظ البيانات على هذا الجهاز."
              : "الخدمات السحابية غير متاحة حالياً. يمكنك متابعة العمل وحفظ البيانات على هذا الجهاز.",
        ),
      ),
    );
  }

  Widget _buildAccountCard(User user) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.person),
              ),
              title: Text(user.displayName ?? "حساب Google"),
              subtitle: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  user.email ?? "لا يوجد بريد إلكتروني",
                  textAlign: TextAlign.right,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) =>
      intl.DateFormat('yyyy/MM/dd HH:mm').format(date.toLocal());

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isWorking = true;
      _statusMessage = null;
    });
    try {
      await _authService.signInWithGoogle();
      if (!mounted) return;
      setState(() {
        _statusMessage = "تم تسجيل الدخول. المزامنة يدوية واختيارية.";
      });
    } catch (error) {
      debugPrint('Google sign-in failed: $error');
      if (!mounted) return;
      setState(() {
        _statusMessage = "تعذر تسجيل الدخول؛ يمكنك المتابعة في الوضع المحلي.";
      });
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _syncAttendance() async {
    setState(() {
      _isWorking = true;
      _statusMessage = null;
    });
    try {
      final result = await _syncService.syncAttendance();
      final syncedAt = DateTime.now();
      await Hive.box('settings')
          .put('last_cloud_sync_at', syncedAt.toIso8601String());
      if (!mounted) return;
      setState(() {
        _lastSyncedAt = syncedAt;
        _statusMessage = _syncSummary(result);
      });
    } catch (error) {
      debugPrint('Attendance sync failed: $error');
      if (!mounted) return;
      setState(() {
        _statusMessage =
            "تعذرت المزامنة؛ بياناتك ما زالت محفوظة على هذا الجهاز.";
      });
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _syncSummary(FirestoreSyncResult result) {
    final uploaded = result.uploadedRecords;
    final downloaded = result.downloadedRecords;
    if (uploaded > 0 && downloaded > 0) {
      return "تمت المزامنة — تم رفع $uploaded واستيراد $downloaded";
    }
    if (uploaded > 0) {
      return "تمت المزامنة — تم رفع $uploaded يوماً";
    }
    if (downloaded > 0) {
      return "تمت المزامنة — تم استيراد $downloaded يوماً";
    }
    return "البيانات متطابقة ومحدّثة";
  }

  void _showRestoreConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("استعادة النسخة الاحتياطية"),
        content: const Text(
          "سيتم تنزيل سجلات الحضور من السحابة وإضافتها إلى جهازك.\n\n"
          "• الأيام غير الموجودة محلياً: ستُضاف كسجلات جديدة.\n"
          "• الأيام الموجودة محلياً: سيتم استبدالها بالبيانات السحابية.\n\n"
          "ننصح بأخذ نسخة احتياطية محلية قبل المتابعة.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _restoreBackup();
            },
            child: const Text("استعادة"),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreBackup() async {
    setState(() {
      _isWorking = true;
      _statusMessage = null;
    });

    try {
      final result = await _syncService.restoreBackup();
      if (!mounted) return;

      setState(() {
        _statusMessage = _restoreSummary(result);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_restoreSummary(result)),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on StateError catch (e) {
      debugPrint('Restore failed: $e');
      if (!mounted) return;
      setState(() {
        _statusMessage = "لا توجد نسخة احتياطية سحابية لاستعادتها.";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("لا توجد نسخة احتياطية سحابية لاستعادتها."),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      debugPrint('Restore failed: $error');
      if (!mounted) return;
      setState(() {
        _statusMessage = "تعذرت الاستعادة؛ تحقق من الاتصال بالإنترنت.";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("تعذرت الاستعادة؛ تحقق من الاتصال بالإنترنت."),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _restoreSummary(FirestoreRestoreResult result) {
    final added = result.addedRecords;
    final overwritten = result.overwrittenRecords;

    if (added == 0 && overwritten == 0) {
      return "النسخة السحابية فارغة";
    }
    if (added > 0 && overwritten > 0) {
      return "تمت الاستعادة — أضيف $added يوماً واستُبدل $overwritten يوماً";
    }
    if (added > 0) {
      return "تمت الاستعادة — أضيف $added يوماً من النسخة السحابية";
    }
    return "تمت الاستعادة — استُبدلت بيانات $overwritten يوماً";
  }

  Future<void> _signOut() async {
    setState(() {
      _isWorking = true;
    });
    try {
      await _authService.signOut();
      if (!mounted) return;
      setState(() {
        _statusMessage = "تم تسجيل الخروج. يستمر التطبيق في الوضع المحلي.";
      });
    } catch (error) {
      debugPrint('Sign-out failed: $error');
      if (!mounted) return;
      setState(() {
        _statusMessage =
            "تعذر إكمال تسجيل الخروج؛ يمكنك المتابعة في الوضع المحلي.";
      });
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }
}
