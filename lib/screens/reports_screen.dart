import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart' as intl;

import '../models/attendance.dart';
import '../widgets/custom_app_bar.dart';
import '../utils/page_transitions.dart';
import 'reports_tables_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final attendanceBox = Hive.box<DailyRecord>('attendance');
  DateTime selectedMonth = DateTime.now();

  List<DailyRecord> _getFilteredRecords() {
    return attendanceBox.values.where((record) {
      return record.date.year == selectedMonth.year &&
          record.date.month == selectedMonth.month;
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Widget build(BuildContext context) {
    final records = _getFilteredRecords();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomWosoolAppBar(
        title: "التقارير الشهرية",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.table_chart_outlined, color: Colors.white, size: 26),
            onPressed:
                records.isEmpty ? null : () => _navigateToTablesScreen(records),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildMonthPicker(),
          Expanded(
            child: records.isEmpty
                ? const Center(child: Text("لا توجد سجلات لهذا الشهر"))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: records.length,
                    itemBuilder: (context, index) =>
                        _buildRecordCard(records[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(DailyRecord record) {
    double dailyTotal = 0;
    double effectiveCount = 0;
    record.workersStatus.forEach((name, value) {
      dailyTotal += (value * record.priceAtTime);
      effectiveCount += value;
    });

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
        ],
      ),
      child: ListTile(
        title: Text(
          intl.DateFormat('EEEE, d MMMM', 'ar').format(record.date),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("الحضور الفعلي: ${effectiveCount.toStringAsFixed(1)} عامل | المبلغ: ${dailyTotal.toStringAsFixed(1)} ج.م"),
            if (record.dailyNote != null)
              Text("ملاحظة: ${record.dailyNote}", style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_note, color: Colors.blueAccent),
              onPressed: () async {
                await Navigator.pushNamed(context, '/edit', arguments: record);
                setState(() {});
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined,
                  color: Colors.redAccent),
              onPressed: () => _confirmDelete(record),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthPicker() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.blueAccent),
            onPressed: () => setState(() => selectedMonth =
                DateTime(selectedMonth.year, selectedMonth.month - 1)),
          ),
          Text(
            intl.DateFormat('MMMM yyyy', 'ar').format(selectedMonth),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.blueAccent),
            onPressed: () => setState(() => selectedMonth =
                DateTime(selectedMonth.year, selectedMonth.month + 1)),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(DailyRecord record) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("حذف السجل", textAlign: TextAlign.right),
        content: const Text("هل أنت متأكد من حذف هذا السجل نهائياً؟",
            textAlign: TextAlign.right),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("إلغاء")),
          TextButton(
            onPressed: () {
              record.delete();
              setState(() {});
              Navigator.pop(context);
            },
            child: const Text("حذف", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _navigateToTablesScreen(List<DailyRecord> records) {
    Navigator.push(
      context,
      PageTransitions.slideTransition(
        ReportsTablesScreen(records: records, selectedMonth: selectedMonth),
        const RouteSettings(name: '/reports_tables'),
      ),
    );
  }
}
