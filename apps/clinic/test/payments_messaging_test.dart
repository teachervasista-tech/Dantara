import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plans_billing_test.dart' show ashaId, now, openAshaTab, pumpApp, tapVisible;

/// Bills Asha's completed root canal (₹6,000).
Future<Invoice> billRootCanal(DemoRepository repo) async {
  final pid = await ashaId(repo);
  final rct = (await repo.plans(pid)).firstWhere((p) => p.status == PlanStatus.completed);
  return repo.issueInvoice(draftInvoice(
    patientId: pid,
    patientName: 'Asha Rao',
    date: now,
    branchStateCode: '29',
    billables: billablePlanItems(rct, [rct.items.single.id]),
  ));
}

Future<InvoiceBalance> balanceOf(DemoRepository repo, Invoice invoice) async => invoiceBalances(
      [invoice],
      await repo.payments(patientId: invoice.patientId),
      await repo.creditNotes(patientId: invoice.patientId),
    ).single;

String? textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data;

void main() {
  group('demo repository mirrors the payment rules', () {
    test('part payments, overpayment refused, advances allowed', () async {
      final repo = DemoRepository(today: now);
      final inv = await billRootCanal(repo);
      await repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(2000), method: PaymentMethod.upi, reference: 'UTR1');
      expect((await balanceOf(repo, inv)).outstanding, Money.rupees(4000));
      expect(
        () => repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(4001), method: PaymentMethod.cash),
        throwsArgumentError,
      );
      await repo.recordPayment(patientId: inv.patientId, amount: Money.rupees(10000), method: PaymentMethod.cash);
      expect((await repo.payments(patientId: inv.patientId)).where((p) => p.isAdvance), hasLength(1));
      expect(
        () => repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(1), method: PaymentMethod.paymentLink),
        throwsArgumentError,
        reason: 'links are paid online, not recorded by staff',
      );
    });

    test('refunds are limited to what is left of the payment and reopen the balance', () async {
      final repo = DemoRepository(today: now);
      final inv = await billRootCanal(repo);
      final p = await repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(6000), method: PaymentMethod.card);
      expect((await balanceOf(repo, inv)).state, InvoicePaymentState.paid);
      await repo.refundPayment(p, amount: Money.rupees(1000), method: PaymentMethod.card, reason: 'Crown not needed');
      expect((await balanceOf(repo, inv)).outstanding, Money.rupees(1000));
      expect(() => repo.refundPayment(p, amount: Money.rupees(5001), method: PaymentMethod.card, reason: 'x'), throwsArgumentError);
      expect(() => repo.refundPayment(p, amount: Money.rupees(1), method: PaymentMethod.card, reason: ' '), throwsArgumentError);
    });

    test('credit notes have their own series and cannot exceed the invoice', () async {
      final repo = DemoRepository(today: now);
      final inv = await billRootCanal(repo);
      final c1 = await repo.issueCreditNote(inv, amount: Money.rupees(500), reason: 'Goodwill');
      expect(c1.number, 'DEMOC/26-27/0001');
      expect((await balanceOf(repo, inv)).outstanding, Money.rupees(5500));
      expect(() => repo.issueCreditNote(inv, amount: Money.rupees(5501), reason: 'Too much'), throwsArgumentError);
      expect((await repo.issueCreditNote(inv, amount: Money.rupees(100), reason: 'Rounding')).number, 'DEMOC/26-27/0002');
    });

    test('payment links count only once paid; cancelled links never', () async {
      final repo = DemoRepository(today: now);
      final inv = await billRootCanal(repo);
      final link = await repo.createPaymentLink(inv, sendWhatsApp: true);
      expect(link.status, PaymentStatus.pending);
      expect(link.amount, Money.rupees(6000));
      expect((await balanceOf(repo, inv)).outstanding, Money.rupees(6000));
      final msg = (await repo.messageLog(patientId: inv.patientId)).first;
      expect(msg.kind, MessageKind.paymentLink);
      expect(repo.messageVars(msg.id), {'link': link.paymentUrl, 'amount': '₹6,000'});

      await repo.markLinkPaid(link.id);
      expect((await balanceOf(repo, inv)).state, InvoicePaymentState.paid);
      expect(() => repo.createPaymentLink(inv), throwsArgumentError, reason: 'nothing left to pay');
      final paid = (await repo.payments(patientId: inv.patientId)).first;
      expect(() => repo.cancelPaymentLink(paid), throwsStateError);
    });

    test('cash-up: expected by method, variance, closed once', () async {
      final repo = DemoRepository(today: now);
      final inv = await billRootCanal(repo);
      final cash = await repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(3000), method: PaymentMethod.cash);
      await repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(2000), method: PaymentMethod.upi);
      await repo.refundPayment(cash, amount: Money.rupees(500), method: PaymentMethod.cash, reason: 'Overcharged');
      final closed = await repo.closeCashUp(now, countedCash: Money.rupees(2400), note: 'Short by 100');
      expect(closed.expected, {PaymentMethod.cash: Money.rupees(2500), PaymentMethod.upi: Money.rupees(2000)});
      expect(closed.variance, Money.rupees(-100));
      expect((await repo.payments(day: now)).every((p) => p.cashUpId != null), isTrue);
      expect(() => repo.closeCashUp(now, countedCash: Money.none), throwsStateError);
      expect(() => repo.closeCashUp(now.add(const Duration(days: 1)), countedCash: Money.none), throwsArgumentError);
    });

    test('messages respect WhatsApp consent, STOP and switched-off templates', () async {
      final repo = DemoRepository(today: now);
      final pid = await ashaId(repo);
      expect(await repo.queueMessage(patientId: pid, kind: MessageKind.recall, vars: {'reason': 'cleaning'}), MessageStatus.queued);
      repo.optedOut.add(pid);
      expect(await repo.queueMessage(patientId: pid, kind: MessageKind.recall), MessageStatus.skippedNoConsent);
      final recall = (await repo.messageTemplates()).firstWhere((t) => t.kind == MessageKind.recall);
      await repo.saveMessageTemplate(recall.copyWith(active: false));
      expect(() => repo.queueMessage(patientId: pid, kind: MessageKind.recall), throwsStateError);
      expect(() => repo.saveMessageTemplate(recall.copyWith(body: 'Hi {{nickname}}')), throwsArgumentError);
    });
  });

  testWidgets('record a part payment at the desk and print the receipt', (tester) async {
    final h = await pumpApp(tester);
    final inv = await billRootCanal(h.repo);
    await openAshaTab(tester, 'Billing');
    expect(find.text('₹6,000 due'), findsOneWidget);
    expect(find.byKey(ValueKey('invoice-state-${inv.number}')), findsOneWidget);

    await tester.tap(find.byKey(const Key('record-payment')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('payment-amount')), '2,000');
    await tester.tap(find.byKey(const Key('method-upi')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('payment-reference')), '412345678901');
    await tester.tap(find.byKey(const Key('payment-save')));
    await tester.pumpAndSettle();

    expect(h.printed.single.$1, 'Receipt Asha Rao');
    expect(String.fromCharCodes(h.printed.single.$2.take(5)), '%PDF-');
    expect(find.text('₹4,000 due'), findsWidgets);
    expect(find.textContaining('₹2,000 · UPI'), findsOneWidget);
    expect((await h.repo.payments(patientId: inv.patientId)).single.reference, '412345678901');
  });

  testWidgets('more than what is due is refused in the payment dialog', (tester) async {
    final h = await pumpApp(tester);
    await billRootCanal(h.repo);
    await openAshaTab(tester, 'Billing');
    await tester.tap(find.byKey(const Key('record-payment')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('payment-amount')), '7000');
    await tester.tap(find.byKey(const Key('payment-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Record the rest as an advance'), findsOneWidget);
    expect(h.printed, isEmpty);
  });

  testWidgets('payment link shows a QR to scan and goes out on WhatsApp', (tester) async {
    final h = await pumpApp(tester);
    final inv = await billRootCanal(h.repo);
    await openAshaTab(tester, 'Billing');
    await tester.tap(find.byKey(ValueKey('invoice-menu-${inv.number}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Payment link / QR'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('link-create')));
    await tester.pumpAndSettle();

    expect(find.text('Scan to pay ₹6,000'), findsOneWidget);
    final link = (await h.repo.payments(patientId: inv.patientId)).single;
    expect(find.text(link.paymentUrl!), findsOneWidget);
    expect((await h.repo.messageLog()).first.kind, MessageKind.paymentLink);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Link sent, not paid yet'), findsNothing);
    expect(find.textContaining('Link sent, not paid yet'), findsOneWidget);
  });

  testWidgets('close the day: a short count needs a note', (tester) async {
    final h = await pumpApp(tester);
    final inv = await billRootCanal(h.repo);
    await h.repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(1500), method: PaymentMethod.cash);
    await h.repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(1000), method: PaymentMethod.card);
    await tester.tap(find.text('Billing').first);
    await tester.pumpAndSettle();
    expect(find.text('₹2,500'), findsOneWidget, reason: 'collected today');
    await tester.tap(find.byKey(const Key('open-cash-up')));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'cash-up-cash'), '₹1,500');
    expect(textOf(tester, 'cash-up-total'), '₹2,500');

    await tester.enterText(find.byKey(const Key('cash-counted')), '1400');
    await tapVisible(tester, find.byKey(const Key('close-day')));
    expect(find.textContaining('short by ₹100'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cash-note')), 'Change given from the drawer');
    await tapVisible(tester, find.byKey(const Key('close-day')));

    expect(textOf(tester, 'cash-up-variance'), '-₹100');
    expect((await h.repo.cashUp(now))!.note, 'Change given from the drawer');
  });

  testWidgets('send a treatment plan on WhatsApp', (tester) async {
    final h = await pumpApp(tester);
    await openAshaTab(tester, 'Treatment plan');
    await tapVisible(tester, find.byKey(const Key('share-plan')));
    expect(find.text('Treatment plan queued on WhatsApp'), findsOneWidget);
    final pid = await ashaId(h.repo);
    final draft = (await h.repo.plans(pid)).firstWhere((p) => p.isEditable);
    expect(draft.status, PlanStatus.presented, reason: 'the link shows a fixed version');
    expect((await h.repo.messageLog(patientId: pid)).single.kind, MessageKind.planShare);
  });

  testWidgets('recall queue sends a WhatsApp recall', (tester) async {
    final h = await pumpApp(tester);
    await tester.tap(find.text('Schedule').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Recalls'));
    await tester.pumpAndSettle();
    final venkat = (await h.repo.recalls()).firstWhere((r) => r.patientName == 'Venkat Iyer');
    await tester.tap(find.byKey(ValueKey('recall-whatsapp-${venkat.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Recall queued on WhatsApp'), findsOneWidget);
    expect((await h.repo.recalls()).firstWhere((r) => r.id == venkat.id).status, RecallStatus.messaged);
    final msg = (await h.repo.messageLog()).single;
    expect(msg.kind, MessageKind.recall);
    expect(h.repo.messageVars(msg.id), {'reason': venkat.reason});
  });

  testWidgets('switch off a WhatsApp template and reject unknown placeholders', (tester) async {
    final h = await pumpApp(tester);
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp and SMS messages'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('template-recall')));
    await tester.pumpAndSettle();
    expect((await h.repo.messageTemplates()).firstWhere((t) => t.kind == MessageKind.recall).active, isFalse);

    await tester.tap(find.byKey(const ValueKey('edit-template-receipt')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('template-body')), 'Thanks {{nickname}}');
    await tester.tap(find.byKey(const Key('template-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unknown placeholders: {{nickname}}'), findsOneWidget);
  });

  testWidgets('set up the SMS sent when WhatsApp fails', (tester) async {
    final h = await pumpApp(tester);
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WhatsApp and SMS messages'));
    await tester.pumpAndSettle();
    expect(find.textContaining('reminder_v1 · no SMS'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('edit-template-appointment_reminder')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Confirm or change: {{link}}'), findsOneWidget, reason: 'suggested DLT wording');
    expect(find.textContaining('1 SMS before placeholders'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('template-sms-id')), 'not valid!');
    await tester.tap(find.byKey(const Key('template-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('exactly as MSG91 shows it'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('template-sms-id')), '65f1c0a2d6fc0512');
    await tester.tap(find.byKey(const Key('template-save')));
    await tester.pumpAndSettle();
    final t = (await h.repo.messageTemplates()).firstWhere((t) => t.kind == MessageKind.appointmentReminder);
    expect((t.smsTemplateId, t.smsReady), ('65f1c0a2d6fc0512', true));
    expect(find.textContaining('reminder_v1 · SMS 65f1c0a2d6fc0512'), findsOneWidget);
  });

  testWidgets('billing tab, payment dialog and cash-up fit a phone screen', (tester) async {
    final h = await pumpApp(tester, size: const Size(390, 844));
    final inv = await billRootCanal(h.repo);
    await h.repo.recordPayment(patientId: inv.patientId, invoiceId: inv.id, amount: Money.rupees(1000), method: PaymentMethod.bankTransfer, reference: 'NEFT-REF-0001');
    // Her visit is finished, so it is at the bottom of Today.
    await tester.scrollUntilVisible(find.text('Asha Rao'), 200, scrollable: find.descendant(of: find.byKey(const Key('today-list')), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha Rao'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(TabBar), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Billing'));
    await tester.pumpAndSettle();
    expect(find.text('₹5,000 due'), findsWidgets);
    await tester.tap(find.byKey(const Key('record-payment')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('method-bankTransfer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('payment-reference')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billing').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-cash-up')));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'cash-up-bankTransfer'), '₹1,000');
  });
}
