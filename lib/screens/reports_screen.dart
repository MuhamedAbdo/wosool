import 'package:material_ui/material_ui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart' as intl;

import 'package:fl_chart/fl_chart.dart';

import '../models/attendance.dart';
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
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(records),
          SliverToBoxAdapter(child: _buildMonthPicker()),
          if (records.isNotEmpty)
            SliverToBoxAdapter(child: _buildChartSection(records)),
          if (records.isEmpty)
            const SliverFillRemaining(
              child: Center(child: Text("لا توجد سجلات لهذا الشهر")),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildRecordCard(records[index], index),
                  childCount: records.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(List<DailyRecord> records) {
    return SliverAppBar(
      expandedHeight: 0,
      floating: true,
      pinned: true,
      backgroundColor: const Color(0xFF4A80F0),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      leading: IconButton(
        icon:
            const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 22),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        "التقارير",
        style: TextStyle(
            fontFamily: 'Amiri',
            fontWeight: FontWeight.bold,
            color: Colors.white),
      ),
      centerTitle: true,
      actions: [
        IconButton(
          icon: const Icon(Icons.table_chart_outlined,
              color: Colors.white, size: 26),
          onPressed:
              records.isEmpty ? null : () => _navigateToTablesScreen(records),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildChartSection(List<DailyRecord> records) {
    // حساب الإيرادات الأسبوعية
    Map<int, double> weeklyRevenue = {};
    for (var record in records) {
      // الحصول على رقم الأسبوع في الشهر (تقريبياً)
      int week = ((record.date.day - 1) / 7).floor() + 1;
      double dayTotal = 0;
      record.workersStatus.forEach((name, v) {
        double val = 0;
        if (v == 1.1 || v == 1.0) {
          val = 1.0;
        } else if (v == 0.5 || v == 0.6) {
          val = 0.5;
        } else {
          val = v;
        }
        dayTotal += (val * record.priceAtTime);
      });
      weeklyRevenue[week] = (weeklyRevenue[week] ?? 0) + dayTotal;
    }

    List<BarChartGroupData> barGroups = [];
    for (int i = 1; i <= 5; i++) {
      double val = weeklyRevenue[i] ?? 0;
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: val,
              color: const Color(0xFF4A80F0),
              width: 22,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(6)),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: weeklyRevenue.values.isEmpty
                    ? 100
                    : weeklyRevenue.values.reduce((a, b) => a > b ? a : b) *
                        1.1,
                color: Colors.blue.withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "الإيرادات الأسبوعية (ج.م)",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 25),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: (weeklyRevenue.values.isEmpty
                        ? 100
                        : weeklyRevenue.values
                            .reduce((a, b) => a > b ? a : b)) *
                    1.2,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => Colors.blueAccent,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        "${rod.toY.toStringAsFixed(0)} ج",
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text("أسبوع ${value.toInt()}",
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.grey)),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: barGroups,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(DailyRecord record, int index) {
    double dailyTotal = 0;
    double effectiveCount = 0;
    record.workersStatus.forEach((name, v) {
      double val = 0;
      if (v == 1.1 || v == 1.0) {
        val = 1.0;
      } else if (v == 0.5 || v == 0.6) {
        val = 0.5;
      } else {
        val = v;
      }

      dailyTotal += (val * record.priceAtTime);
      effectiveCount += val;
    });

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
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            title: Text(
              intl.DateFormat('EEEE, d MMMM', 'ar').format(record.date),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    "الحضور الفعلي: ${effectiveCount.toStringAsFixed(1)} عامل | المبلغ: ${dailyTotal.toStringAsFixed(1)} ج.م"),
                if (record.dailyNote != null)
                  Text("ملاحظة: ${record.dailyNote}",
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_note, color: Colors.blueAccent),
                  onPressed: () async {
                    await Navigator.pushNamed(context, '/edit',
                        arguments: record);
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: Text(
              intl.DateFormat('MMMM yyyy', 'ar').format(selectedMonth),
              key: ValueKey<String>(selectedMonth.toString()),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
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
