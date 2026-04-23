import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/attendance.dart';
import '../widgets/custom_app_bar.dart';
import '../utils/page_transitions.dart';
import '../providers/theme_provider.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Box settingsBox;
  late Box<DailyRecord> attendanceBox;
  bool _isBoxesInitialized = false;

  Map<String, Map<String, bool>> currentAttendance = {};
  List<String> temporaryWorkers = [];
  DateTime selectedDate = DateTime.now();
  String temporaryDriver = "";
  double? temporaryPrice;
  String? temporaryNote;
  bool isDateLocked = false;

  @override
  void initState() {
    super.initState();
    _initBoxes();
  }

  Future<void> _initBoxes() async {
    try {
      settingsBox = await Hive.openBox('settings');
      attendanceBox = await Hive.openBox<DailyRecord>('attendance');
      setState(() {
        _isBoxesInitialized = true;
      });
      _checkDateLock();
    } catch (e) {
      debugPrint('Error opening boxes: $e');
      setState(() {
        _isBoxesInitialized = false;
      });
    }
  }

  // فحص هل التاريخ له سجل محفوظ أم لا
  void _checkDateLock() {
    DailyRecord? existingRecord;
    try {
      // البحث عن السجل المطابق للتاريخ المختار بشكل طازج من الصندوق
      existingRecord = attendanceBox.values.firstWhere(
        (r) =>
            r.date.year == selectedDate.year &&
            r.date.month == selectedDate.month &&
            r.date.day == selectedDate.day,
      );
    } catch (e) {
      existingRecord = null;
    }

    if (existingRecord != null) {
      final record = existingRecord;
      setState(() {
        isDateLocked = record.isLocked;
        temporaryDriver = record.driverName;
        temporaryPrice = record.priceAtTime;
        temporaryNote = record.dailyNote;

        currentAttendance.clear();
        temporaryWorkers.clear();

        List<String> permanentWorkers =
            settingsBox.get('workers', defaultValue: <String>[]).cast<String>();

        record.workersStatus.forEach((name, value) {
          currentAttendance[name] = {
            "am": value >= 0.5,
            "pm": value == 1.0,
          };
          if (!permanentWorkers.contains(name)) {
            temporaryWorkers.add(name);
          }
        });
      });
    } else {
      setState(() {
        isDateLocked = false;
        currentAttendance.clear();
        temporaryWorkers.clear();
        temporaryDriver = "";
        temporaryPrice = null;
        temporaryNote = null;
      });
    }
  }

  void _addTemporaryWorker() {
    if (isDateLocked) return;
    TextEditingController tempNameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("إضافة عامل مؤقت اليوم", textAlign: TextAlign.center),
        content: TextField(
          controller: tempNameCtrl,
          textAlign: TextAlign.right,
          decoration: const InputDecoration(
            hintText: "اسم العامل",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            onPressed: () {
              if (tempNameCtrl.text.isNotEmpty) {
                setState(() {
                  String name = tempNameCtrl.text;
                  temporaryWorkers.add(name);
                  currentAttendance[name] = {"am": true, "pm": false};
                });
                Navigator.pop(context);
              }
            },
            child: const Text("إضافة"),
          ),
        ],
      ),
    );
  }

  void _addTemporaryNote() {
    TextEditingController noteCtrl = TextEditingController(text: temporaryNote ?? "");
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("ملاحظة اليوم", textAlign: TextAlign.center),
        content: TextField(
          controller: noteCtrl,
          textAlign: TextAlign.right,
          maxLines: 3,
          enabled: !isDateLocked,
          decoration: const InputDecoration(
            hintText: "أضف ملاحظة (اختياري)",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isDateLocked ? "إغلاق" : "إلغاء"),
          ),
          if (!isDateLocked)
            ElevatedButton(
              onPressed: () {
                setState(() {
                  temporaryNote = noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null;
                });
                Navigator.pop(context);
              },
              child: const Text("حفظ"),
            ),
        ],
      ),
    );
  }

  void _addTemporaryPrice() {
    if (isDateLocked) return;
    TextEditingController priceCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("تعديل تكلفة الرحلة اليوم", textAlign: TextAlign.center),
        content: TextField(
          controller: priceCtrl,
          textAlign: TextAlign.right,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: "التكلفة الجديدة",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            onPressed: () {
              if (priceCtrl.text.isNotEmpty) {
                setState(() {
                  temporaryPrice = double.tryParse(priceCtrl.text);
                });
                Navigator.pop(context);
              }
            },
            child: const Text("تحديد"),
          ),
        ],
      ),
    );
  }

  void _addTemporaryDriver() {
    if (isDateLocked) return;
    TextEditingController driverCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("إضافة سائق مؤقت اليوم", textAlign: TextAlign.center),
        content: TextField(
          controller: driverCtrl,
          textAlign: TextAlign.right,
          decoration: const InputDecoration(
            hintText: "اسم السائق",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            onPressed: () {
              if (driverCtrl.text.isNotEmpty) {
                setState(() {
                  temporaryDriver = driverCtrl.text;
                });
                Navigator.pop(context);
              }
            },
            child: const Text("تحديد"),
          ),
        ],
      ),
    );
  }

  void _handleBulkAction(List<String> allWorkers, bool toAwda) {
    if (isDateLocked) return;

    setState(() {
      for (var name in allWorkers) {
        currentAttendance.putIfAbsent(name, () => {"am": false, "pm": false});
        if (toAwda) {
          currentAttendance[name]!["am"] = true;
          currentAttendance[name]!["pm"] = true;
        } else {
          currentAttendance[name]!["am"] = true;
          currentAttendance[name]!["pm"] = false;
        }
      }
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            toAwda ? "✅ تم تسجيل الجميع عودة" : "✅ تم تسجيل الجميع ذهاب",
            textAlign: TextAlign.center),
        backgroundColor: toAwda ? Colors.green : Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showLockConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("إنهاء الوردية وقفل السجل؟", textAlign: TextAlign.center),
        content: const Text(
          "بعد قفل السجل لن تتمكن من تعديله مرة أخرى اليوم. هل أنت متأكد؟",
          textAlign: TextAlign.right,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("إلغاء"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(context);
              _saveDailyRecord(isLocking: true);
            },
            child: const Text("نعم، قفل السجل", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isBoxesInitialized) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: CustomWosoolAppBar(
          title: "وُصول",
          leading: IconButton(
            icon: const Icon(Icons.analytics_outlined,
                color: Colors.white, size: 28),
            onPressed: () async {
              await Navigator.push(
                context,
                PageTransitions.slideTransition(const ReportsScreen(),
                    const RouteSettings(name: '/reports')),
              );
            },
          ),
          actions: [
            IconButton(
              icon: Icon(
                temporaryNote != null ? Icons.edit_note : Icons.note_add_outlined,
                color: temporaryNote != null ? Colors.amberAccent : Colors.white,
                size: 28,
              ),
              onPressed: _addTemporaryNote,
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined,
                  color: Colors.white, size: 28),
              onPressed: () async {
                await Navigator.push(
                  context,
                  PageTransitions.slideTransition(const SettingsScreen(),
                      const RouteSettings(name: '/settings')),
                );
              },
            ),
          ],
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final themeProvider = Provider.of<ThemeProvider>(context);
    String currentDriver =
        temporaryDriver.isNotEmpty ? temporaryDriver : themeProvider.mainDriver;

    List<String> permanentWorkers =
        settingsBox.get('workers', defaultValue: <String>[]).cast<String>();

    List<String> allWorkers = isDateLocked
        ? currentAttendance.keys.toList()
        : [...permanentWorkers, ...temporaryWorkers];

    double defaultPrice = settingsBox.get('tripPrice', defaultValue: 65.0);
    double price = temporaryPrice ?? defaultPrice;

    double effectiveWorkerCount = 0;
    currentAttendance.forEach((name, status) {
      if (status["am"] == true) effectiveWorkerCount += 0.5;
      if (status["pm"] == true) effectiveWorkerCount += 0.5;
    });
    double totalMoney = effectiveWorkerCount * price;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomWosoolAppBar(
        title: "وُصول",
        titleWidget: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            "السائق: $currentDriver",
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.analytics_outlined,
              color: Colors.white, size: 28),
          onPressed: () async {
            // انتظار العودة من صفحة التقارير
            await Navigator.push(
              context,
              PageTransitions.slideTransition(
                  const ReportsScreen(), const RouteSettings(name: '/reports')),
            );
            // تحديث البيانات فور العودة
            _checkDateLock();
          },
        ),
        actions: [
          IconButton(
            icon: Icon(
              temporaryNote != null ? Icons.edit_note : Icons.note_add_outlined,
              color: temporaryNote != null ? Colors.amberAccent : Colors.white,
              size: 28,
            ),
            onPressed: _addTemporaryNote,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined,
                color: Colors.white, size: 28),
            onPressed: () async {
              // انتظار العودة من صفحة الإعدادات
              await Navigator.push(
                context,
                PageTransitions.slideTransition(const SettingsScreen(),
                    const RouteSettings(name: '/settings')),
              );
              // تحديث البيانات فور العودة (في حال تم تغيير السائق أو السعر أو العمال)
              _checkDateLock();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildDateSelector()),
                SliverToBoxAdapter(child: _buildDriverSection(currentDriver)),
                SliverToBoxAdapter(child: _buildPriceSection(price)),
                if (!isDateLocked)
                  SliverToBoxAdapter(child: _buildBulkActionSection(allWorkers)),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        String name = allWorkers[index];
                        bool isTemp = temporaryWorkers.contains(name);
                        currentAttendance.putIfAbsent(
                            name, () => {"am": false, "pm": false});
                        return _buildWorkerCard(name, isTemp, index);
                      },
                      childCount: allWorkers.length,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _buildBottomPanel(totalMoney, effectiveWorkerCount),
        ],
      ),
      floatingActionButton: null,
    );
  }

  Widget _buildDateSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: InkWell(
        onTap: () async {
          DateTime? picked = await showDatePicker(
            context: context,
            initialDate: selectedDate,
            firstDate: DateTime(2024),
            lastDate: DateTime(2030),
          );
          if (picked != null) {
            setState(() {
              selectedDate = picked;
              _checkDateLock();
            });
          }
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calendar_today,
                  color: Color(0xFF4A80F0), size: 18),
              const SizedBox(width: 10),
              Text(
                DateFormat('EEEE, d MMMM yyyy', 'ar').format(selectedDate),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              if (isDateLocked) ...[
                const SizedBox(width: 10),
                const Icon(Icons.lock, color: Colors.orange, size: 18),
              ]
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPriceSection(double currentPrice) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.attach_money, color: Color(0xFF4A80F0), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "تكلفة الرحلة اليوم: ${currentPrice.toStringAsFixed(1)} جنيه",
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            if (!isDateLocked)
              IconButton(
                icon: Icon(
                  temporaryPrice == null ? Icons.edit : Icons.clear,
                  color: temporaryPrice == null
                      ? const Color(0xFF4A80F0)
                      : Colors.red,
                  size: 20,
                ),
                onPressed: temporaryPrice == null
                    ? _addTemporaryPrice
                    : () => setState(() => temporaryPrice = null),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverSection(String currentDriver) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.drive_eta, color: Color(0xFF4A80F0), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "السائق اليوم: $currentDriver",
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            if (!isDateLocked)
              IconButton(
                icon: Icon(
                  temporaryDriver.isEmpty ? Icons.person_add : Icons.clear,
                  color: temporaryDriver.isEmpty
                      ? const Color(0xFF4A80F0)
                      : Colors.red,
                  size: 20,
                ),
                onPressed: temporaryDriver.isEmpty
                    ? _addTemporaryDriver
                    : () => setState(() => temporaryDriver = ""),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBulkActionSection(List<String> allWorkers) {
    // التحقق هل الجميع سجل ذهاب أم لا
    bool allZahab = allWorkers.isNotEmpty &&
        allWorkers.every((name) => currentAttendance[name]?["am"] == true);
    // التحقق هل الجميع سجل عودة أيضاً
    bool allAwda = allWorkers.isNotEmpty &&
        allWorkers.every((name) => currentAttendance[name]?["pm"] == true);

    bool showAwda = allZahab && !allAwda;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: ElevatedButton.icon(
              onPressed: () => _handleBulkAction(allWorkers, showAwda),
              icon: Icon(showAwda ? Icons.playlist_add_check : Icons.done_all,
                  color: Colors.white, size: 20),
              label: Text(showAwda ? "تسجيل الجميع عودة" : "تسجيل الجميع ذهاب",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              style: ElevatedButton.styleFrom(
                backgroundColor: showAwda ? Colors.green : Colors.orangeAccent,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                elevation: 2,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _addTemporaryWorker,
              icon: const Icon(Icons.person_add_alt_1,
                  color: Colors.white, size: 20),
              label: const Text("إضافة عامل",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A80F0),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkerCard(String name, bool isTemp, int index) {
    bool am = currentAttendance[name]?["am"] ?? false;
    bool pm = currentAttendance[name]?["pm"] ?? false;

    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 400 + (index * 50).clamp(0, 1000)),
      curve: Curves.easeOutCubic,
      tween: Tween<double>(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 50 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Opacity(
        opacity: isDateLocked ? 0.8 : 1.0,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4))
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4A80F0).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person, color: Color(0xFF4A80F0), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 18)),
                        if (isTemp)
                          const Text("عامل مؤقت",
                              style: TextStyle(color: Colors.orange, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _tripButton(
                        "ذهاب", Icons.wb_sunny, am && !pm, Colors.orange.shade600, () {
                      setState(() {
                        if (am && !pm) {
                          currentAttendance[name]!["am"] = false;
                          currentAttendance[name]!["pm"] = false;
                        } else {
                          currentAttendance[name]!["am"] = true;
                          currentAttendance[name]!["pm"] = false;
                        }
                      });
                    }),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _tripButton("عودة", Icons.check_circle, pm,
                        Colors.green.shade600, () {
                      setState(() {
                        if (pm) {
                          currentAttendance[name]!["pm"] = false;
                          currentAttendance[name]!["am"] = false;
                        } else {
                          currentAttendance[name]!["pm"] = true;
                          currentAttendance[name]!["am"] = true;
                        }
                      });
                    }),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tripButton(String label, IconData icon, bool isSelected, Color color,
      VoidCallback onTap) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: isDateLocked ? null : onTap,
      borderRadius: BorderRadius.circular(15),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? color
              : (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(icon,
                size: 24, color: isSelected ? Colors.white : Colors.grey),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey.shade600,
                  fontSize: 14,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomPanel(double totalMoney, double effectiveCount) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      tween: Tween<double>(begin: 100.0, end: 0.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, value),
          child: child,
        );
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 15),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(35)),
          boxShadow: [const BoxShadow(color: Colors.black12, blurRadius: 15)],
        ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("العدد الفعلي: $effectiveCount عامل",
                  style: const TextStyle(fontSize: 15, color: Colors.grey)),
              Text(
                "${totalMoney.toStringAsFixed(1)} جنيه",
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4A80F0)),
              ),
            ],
          ),
          const SizedBox(height: 15),
          if (isDateLocked)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 15),
              width: double.infinity,
              decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey.shade800
                      : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(18)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle, color: Colors.green.shade500),
                  const SizedBox(width: 8),
                  Text("السجل محفوظ ومقفل",
                      style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black87,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      side: const BorderSide(color: Colors.green),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => _saveDailyRecord(isLocking: false),
                    icon: const Icon(Icons.save_outlined, color: Colors.green),
                    label: const Text("حفظ مسودة",
                        style: TextStyle(
                            color: Colors.green,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4A80F0),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: _showLockConfirmDialog,
                    icon: const Icon(Icons.lock_outline, color: Colors.white),
                    label: const Text("إنهاء الوردية",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
        ],
      ),
      ),
    );
  }

  void _saveDailyRecord({bool isLocking = false}) {
    Map<String, double> finalData = {};
    currentAttendance.forEach((name, status) {
      double val = 0;
      if (status["am"] == true) val += 0.5;
      if (status["pm"] == true) val += 0.5;
      finalData[name] = val;
    });

    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    String driverForToday =
        temporaryDriver.isNotEmpty ? temporaryDriver : themeProvider.mainDriver;

    DailyRecord record = DailyRecord(
      date: selectedDate,
      workersStatus: finalData,
      priceAtTime: temporaryPrice ?? settingsBox.get('tripPrice', defaultValue: 65.0),
      driverName: driverForToday,
      dailyNote: temporaryNote,
      isLocked: isLocking,
    );

    // البحث عن سجل موجود لتحديثه
    int existingIndex = -1;
    for (int i = 0; i < attendanceBox.length; i++) {
      DailyRecord? r = attendanceBox.getAt(i);
      if (r != null &&
          r.date.year == selectedDate.year &&
          r.date.month == selectedDate.month &&
          r.date.day == selectedDate.day) {
        existingIndex = i;
        break;
      }
    }

    if (existingIndex != -1) {
      attendanceBox.putAt(existingIndex, record);
    } else {
      attendanceBox.add(record);
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isLocking ? "تم قفل الوردية بنجاح" : "تم حفظ المسودة بنجاح"),
        backgroundColor: isLocking ? Colors.blueAccent : Colors.green));
    _checkDateLock();
  }
}
