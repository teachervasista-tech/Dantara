import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/consent_texts.dart';
import '../common/pdf_theme.dart';

/// A4 treatment plan for the patient: an estimate with its options, or, once
/// decided, the accepted plan with the consent wording and signature.
Future<Uint8List> buildPlanPdf({
  required ClinicProfile clinic,
  required Patient patient,
  required PlanVersion version,
  required DateTime today,
  PlanDecision? decision,
  String? signatureSvg,
  pw.ThemeData? theme,
}) {
  final doc = pw.Document(title: 'Treatment plan ${patient.fullName}', author: clinic.clinicName, theme: theme);
  String money(Money m) => pdfInr(m, theme);
  final date = DateFormat('d MMM y', 'en_US');
  final shown = version.plan;
  final decided = decision == null ? null : applyDecision(shown, decision);
  final plan = decided ?? shown;
  final selection = decision?.selection ?? const <String, String>{};
  final estimate = plan.estimate(selection: selection, supply: version.supply);
  final age = patient.ageOn(today);
  const small = pw.TextStyle(fontSize: 8);
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);

  pw.Widget itemTable(List<PlanItem> items) => pw.TableHelper.fromTextArray(
    headers: ['Treatment', 'Visit', 'Price', 'Discount', 'Amount'],
    data: [
      for (final i in items)
        [
          i.displayName,
          '${i.phase}',
          money(i.price),
          i.discount.isZero ? '' : money(i.discount),
          money(i.price - i.discount),
        ],
    ],
    headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
    cellStyle: const pw.TextStyle(fontSize: 9),
    columnWidths: {0: const pw.FlexColumnWidth(4), 1: const pw.FlexColumnWidth(0.8)},
    cellAlignments: {
      1: pw.Alignment.center,
      2: pw.Alignment.centerRight,
      3: pw.Alignment.centerRight,
      4: pw.Alignment.centerRight,
    },
    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
  );

  pw.Widget row(String label, String value, {bool strong = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      children: [
        pw.Expanded(child: pw.Text(label, style: strong ? bold : null)),
        pw.Text(value, style: strong ? bold : null),
      ],
    ),
  );

  final fixed = estimate.items.where((i) => !i.isAlternative).toList();
  final groups = decided == null ? shown.optionGroups : const <String, List<String>>{};
  final declined = decided == null
      ? const <PlanItem>[]
      : decided.items
            .where((i) => i.status == PlanItemStatus.declined && decision!.declinedItemIds.contains(i.id))
            .toList();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(clinic.clinicName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.Text(
            [
              clinic.branchName,
              clinic.address,
              if (clinic.phone.isNotEmpty) 'Phone ${clinic.phone}',
            ].where((s) => s.isNotEmpty).join(' · '),
            style: small,
          ),
          pw.Divider(),
        ],
      ),
      footer: (context) =>
          pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: small, textAlign: pw.TextAlign.right),
      build: (context) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  decided == null ? 'Treatment plan — estimate' : 'Treatment plan — ${_decisionWord(decided.status)}',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  '${shown.title} · version ${version.version} · ${date.format(version.createdAt)}',
                  style: small,
                ),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(patient.fullName, style: bold),
                pw.Text([patient.code, if (age != null) '$age y'].join(' · '), style: small),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        if (fixed.isNotEmpty) itemTable(fixed),
        for (final MapEntry(key: group, value: keys) in groups.entries) ...[
          pw.SizedBox(height: 12),
          pw.Text('Choose one option', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          for (final (n, key) in keys.indexed) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              '${shown.optionLabel(group, key)}${n == 0 ? '  (recommended)' : ''}',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            itemTable(
              shown.items
                  .where((i) => i.optionGroup == group && i.optionKey == key && i.status != PlanItemStatus.declined)
                  .toList(),
            ),
          ],
        ],
        if (decided != null) ...[
          for (final group in selection.keys) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              'Chosen: ${shown.optionLabel(group, selection[group]!)}',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            itemTable(estimate.items.where((i) => i.optionGroup == group).toList()),
          ],
        ],
        pw.SizedBox(height: 12),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 240,
            child: pw.Column(
              children: [
                if (groups.isNotEmpty) pw.Text('Totals with the recommended options', style: small),
                row('Subtotal', money(estimate.subtotal)),
                if (!(estimate.itemDiscounts + estimate.planDiscount).isZero)
                  row('Discounts', '- ${money(estimate.itemDiscounts + estimate.planDiscount)}'),
                if (!estimate.tax.cgst.isZero) row('CGST', money(estimate.tax.cgst)),
                if (!estimate.tax.sgst.isZero) row('SGST', money(estimate.tax.sgst)),
                if (!estimate.tax.igst.isZero) row('IGST', money(estimate.tax.igst)),
                pw.Divider(),
                row(decided == null ? 'Estimated total' : 'Accepted total', money(estimate.total), strong: true),
                row('Visits · chair time', '${estimate.visits} · ${estimate.chairMinutes} min'),
              ],
            ),
          ),
        ),
        if (declined.isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text('Not accepted for now', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          for (final i in declined) pw.Bullet(text: i.displayName, style: const pw.TextStyle(fontSize: 9)),
        ],
        pw.SizedBox(height: 16),
        if (decision != null && decision.isAcceptance) ...[
          pw.Text('Consent', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.Text(ConsentTexts.text('treatment_plan', 'v1'), style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 10),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (signatureSvg != null) pw.SizedBox(width: 180, height: 60, child: pw.SvgImage(svg: signatureSvg)),
                  pw.Container(width: 180, height: 0.5, color: PdfColors.grey700),
                  pw.Text(
                    '${decision.signedName ?? ''} · ${date.format(decision.at)} ${DateFormat('h:mm a', 'en_US').format(decision.at)}',
                    style: small,
                  ),
                ],
              ),
            ],
          ),
        ] else
          pw.Text(
            'This is an estimate. Fees may change if the treatment needs to change; you will be told before any change. '
            'Ask us about anything you would like explained.',
            style: small,
          ),
      ],
    ),
  );
  return doc.save();
}

String _decisionWord(PlanStatus s) => switch (s) {
  PlanStatus.accepted => 'accepted',
  PlanStatus.partiallyAccepted => 'accepted in part',
  PlanStatus.declined => 'declined',
  _ => s.name,
};
