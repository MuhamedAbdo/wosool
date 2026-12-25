import 'package:material_ui/material_ui.dart';
import '../models/attendance.dart';
import '../widgets/custom_app_bar.dart'; // تأكد من استيراد الـ Widget المخصص

class EditRecordScreen extends StatefulWidget {
  const EditRecordScreen({super.key});

  @override
  State<EditRecordScreen> createState() => _EditRecordScreenState();
}

class _EditRecordScreenState extends State<EditRecordScreen> {
  late DailyRecord record;
  late Map<String, Map<String, bool>> editableStatus;
  bool isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!isInitialized) {
      record = ModalRoute.of(context)!.settings.arguments as DailyRecord;

      // تحويل القيم الرقمية المخزنة إلى نظام الأزرار (ذهاب/عودة)
      editableStatus = {};
      record.workersStatus.forEach((name, value) {
        editableStatus[name] = {
          "am": value == 0.5 || value == 1.1 || value == 1.0,
          "pm": value == 0.6 || value == 1.1 || value == 1.0,
        };
      });
      isInitialized = true;
    }
  }



  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // --- استخدام الـ AppBar المخصص الجديد ---
      appBar: CustomWosoolAppBar(
        title: "تعديل الحضور",
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.white,
            size: 22,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(left: 16, bottom: 8),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A80F0),
                minimumSize: const Size(50, 50),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: _saveChanges,
              child: const Icon(
                Icons.check,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط عرض التاريخ بشكل منسق
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF4A80F0).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: const Color(0xFF4A80F0).withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.edit_calendar,
                      color: Color(0xFF4A80F0),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      "سجل يوم: ${record.date.year}-${record.date.month}-${record.date.day}",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: isDark ? Colors.white : const Color(0xFF2D3142),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.orange.shade900.withValues(alpha: 0.3) : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? Colors.orange.shade700 : Colors.orange.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.drive_eta,
                        color: Color(0xFF4A80F0),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "السائق: ${record.driverName}",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isDark ? Colors.white : const Color(0xFF2D3142),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 20),
              itemCount: editableStatus.length,
              itemBuilder: (context, index) {
                String name = editableStatus.keys.elementAt(index);
                return _buildEditWorkerCard(name, index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditWorkerCard(String name, int index) {
    bool am = editableStatus[name]!["am"]!;
    bool pm = editableStatus[name]!["pm"]!;
    bool isDark = Theme.of(context).brightness == Brightness.dark;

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
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isDark ? Colors.white : const Color(0xFF2D3142),
              ),
            ),
          ),
          _tripButton(
            label: "ذهاب",
            icon: Icons.wb_sunny_outlined,
            isSelected: am,
            color: Colors.amber.shade700,
            onTap: () => setState(() => editableStatus[name]!["am"] = !am),
          ),
          const SizedBox(width: 10),
          _tripButton(
            label: "عودة",
            icon: Icons.nightlight_round_outlined,
            isSelected: pm,
            color: Colors.indigo.shade700,
            onTap: () => setState(() => editableStatus[name]!["pm"] = !pm),
          ),
        ],
      ),
      ),
    );
  }

  Widget _tripButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : Colors.grey,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _saveChanges() {
    // تحديث البيانات في الكائن الحالي
    record.workersStatus.clear();

    editableStatus.forEach((name, status) {
      double val = 0;
      bool am = status["am"] == true;
      bool pm = status["pm"] == true;

      if (am && pm) {
        val = 1.1;
      } else if (am) {
        val = 0.5;
      } else if (pm) {
        val = 0.6;
      }
      record.workersStatus[name] = val;
    });

    // حفظ التغييرات في Hive
    record.save();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("تم تحديث السجل بنجاح", textAlign: TextAlign.center),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.all(20),
      ),
    );
    Navigator.pop(context);
  }
}
