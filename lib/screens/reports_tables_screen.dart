import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';

import 'package:universal_html/html.dart' as html;

import '../models/attendance.dart';
import '../widgets/custom_app_bar.dart';

class ReportsTablesScreen extends StatefulWidget {
  final List<DailyRecord> records;
  final DateTime selectedMonth;

  const ReportsTablesScreen({
    super.key,
    required this.records,
    required this.selectedMonth,
  });

  @override
  State<ReportsTablesScreen> createState() => _ReportsTablesScreenState();
}

class _ReportsTablesScreenState extends State<ReportsTablesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomWosoolAppBar(
        title: "جداول تقارير ${intl.DateFormat('MMM', 'ar').format(widget.selectedMonth)}",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.picture_as_pdf, color: Colors.white, size: 26),
            onPressed: () => _tabController.index == 0
                ? _generateAndShareCarPdf(widget.records)
                : null,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF4A80F0),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.amberAccent,
              tabs: const [
                Tab(text: "تقرير السيارة"),
                Tab(text: "تقرير العمال"),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCarReportTab(),
                _buildWorkersReportTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarReportTab() {
    double totalAttendance = 0;
    double totalMoney = 0;
    Map<String, double> driverTotals = {};

    List<DataRow> rows = widget.records.map((r) {
      double att = r.workersStatus.values.fold(0.0, (sum, v) => sum + v);
      double money = att * r.priceAtTime;

      totalAttendance += att;
      totalMoney += money;

      String dName = r.driverName.trim();
      if (dName.isEmpty) dName = "غير محدد";

      driverTotals[dName] = (driverTotals[dName] ?? 0.0) + money;

      return DataRow(cells: [
        DataCell(Text(intl.DateFormat('MM/dd').format(r.date))),
        DataCell(Text(dName)),
        DataCell(Text(att.toStringAsFixed(1))),
        DataCell(Text("${money.toStringAsFixed(1)} ج")),
        DataCell(Text(r.dailyNote ?? "-",
            style: const TextStyle(fontSize: 12),
            overflow: TextOverflow.ellipsis)),
      ]);
    }).toList();

    return Column(
      children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                      Colors.blueAccent.withValues(alpha: 0.1)),
                  columns: const [
                    DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('السائق', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('الحضور', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('المبلغ', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: rows,
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).cardColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("إجمالي الحضور: ${totalAttendance.toStringAsFixed(1)}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text("إجمالي المبلغ: ${totalMoney.toStringAsFixed(1)} ج.م",
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.blueAccent)),
                ],
              ),
              if (driverTotals.isNotEmpty) ...[
                const Divider(height: 20, thickness: 1),
                const Text("تفصيل حصص السائقين المستحقة:",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.blueAccent)),
                const SizedBox(height: 8),
                ...driverTotals.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          "${entry.value.toStringAsFixed(1)} ج.م",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.green),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWorkersReportTab() {
    Map<String, double> workerTotals = {};

    for (var record in widget.records) {
      record.workersStatus.forEach((name, value) {
        workerTotals[name] = (workerTotals[name] ?? 0.0) + value;
      });
    }

    if (workerTotals.isEmpty) {
      return const Center(
        child: Text(
          "لا توجد بيانات للعمال في هذا الشهر",
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      );
    }

    List<DataRow> workerRows = workerTotals.entries.map((entry) {
      return DataRow(cells: [
        DataCell(Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(entry.value.toStringAsFixed(1))),
      ]);
    }).toList();

    return Column(
      children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                      Colors.blueAccent.withValues(alpha: 0.1)),
                  columns: const [
                    DataColumn(label: Text('اسم العامل', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('عدد أيام الحضور', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: workerRows,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _generateAndShareCarPdf(List<DailyRecord> records) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final pdf = pw.Document();
      final fontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
      final boldFontData = await rootBundle.load("assets/fonts/Amiri-Bold.ttf");
      final ttfRegular = pw.Font.ttf(fontData);
      final ttfBold = pw.Font.ttf(boldFontData);

      double monthlyTotalMoney = 0;
      double monthlyTotalAttendance = 0;

      // Map لتجميع البيانات لكل سائق
      Map<String, double> driverTotals = {};

      List<List<String>> tableData = records.map((r) {
        double att = r.workersStatus.values.fold(0.0, (sum, v) => sum + v);
        double money = att * r.priceAtTime;

        monthlyTotalAttendance += att;
        monthlyTotalMoney += money;

        // جلب اسم السائق وتنظيف الفراغات
        String dName = r.driverName.trim();
        if (dName.isEmpty) dName = "غير محدد";

        // إضافة المبلغ لحصة السائق في الـ Map
        driverTotals[dName] = (driverTotals[dName] ?? 0.0) + money;

        return [
          r.dailyNote ?? "-",
          "${money.toStringAsFixed(1)} ج.م",
          dName,
          att.toStringAsFixed(1),
          intl.DateFormat('yyyy/MM/dd').format(r.date),
        ];
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(base: ttfRegular, bold: ttfBold),
          textDirection: pw.TextDirection.rtl,
          build: (context) => [
            pw.Center(
                child: pw.Text(
                    "تقرير وصول - ${intl.DateFormat('MMMM yyyy', 'ar').format(widget.selectedMonth)}",
                    style: pw.TextStyle(fontSize: 20, font: ttfBold))),
            pw.SizedBox(height: 20),
            pw.TableHelper.fromTextArray(
              headers: ["ملاحظات", "المبلغ", "السائق", "الحضور", "التاريخ"],
              data: tableData,
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.blueAccent),
              headerStyle: pw.TextStyle(color: PdfColors.white, font: ttfBold),
              cellStyle: pw.TextStyle(font: ttfRegular),
              cellAlignment: pw.Alignment.center,
              columnWidths: {
                0: const pw.FlexColumnWidth(2),
                1: const pw.FlexColumnWidth(1.2),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1),
                4: const pw.FlexColumnWidth(1.2),
              },
            ),
            pw.SizedBox(height: 20),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                    "إجمالي الحضور: ${monthlyTotalAttendance.toStringAsFixed(1)}",
                    style: pw.TextStyle(font: ttfBold, fontSize: 14)),
                pw.Text(
                    "إجمالي المبلغ: ${monthlyTotalMoney.toStringAsFixed(1)} ج.م",
                    style: pw.TextStyle(
                        font: ttfBold,
                        fontSize: 14,
                        color: PdfColors.blueAccent)),
              ],
            ),
            pw.SizedBox(height: 15),

            // قسم حصص السائقين المجمع
            if (driverTotals.isNotEmpty) ...[
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      "تفصيل حصص السائقين المستحقة:",
                      style: pw.TextStyle(
                        font: ttfBold,
                        fontSize: 14,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Divider(color: PdfColors.grey400, thickness: 0.5),
                    ...driverTotals.entries.map((entry) {
                      return pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              entry.key,
                              style:
                                  pw.TextStyle(font: ttfRegular, fontSize: 12),
                            ),
                            pw.Text(
                              "${entry.value.toStringAsFixed(1)} ج.م",
                              style: pw.TextStyle(
                                font: ttfBold,
                                fontSize: 12,
                                color: PdfColors.green700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ],
        ),
      );

      final Uint8List pdfBytes = await pdf.save();
      if (mounted) Navigator.pop(context);

      if (kIsWeb) {
        final blob = html.Blob([pdfBytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.AnchorElement(href: url)
          ..setAttribute("download",
              "report_${intl.DateFormat('yyyy_MM').format(widget.selectedMonth)}.pdf")
          ..click();
        html.Url.revokeObjectUrl(url);
      } else {
        final directory = await getTemporaryDirectory();
        final File file = File("${directory.path}/report.pdf");
        await file.writeAsBytes(pdfBytes);
        await Share.shareXFiles([XFile(file.path)]);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطأ: $e")),
        );
      }
    }
  }
}
