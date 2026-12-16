import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_shared/shared.dart';
import 'package:rotary_mobile/features/donations/presentation/receipt_screen.dart';

void main() {
  testWidgets('makbuz ekranı tutarı, referansı ve simülasyon etiketini gösterir', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ReceiptScreen(
        data: ReceiptData(
          reference: 'sim_1',
          amount: Money.fromMajor(250),
          donorName: 'Ayşe',
          anonymous: true,
          createdAt: DateTime(2026, 12, 16, 9, 30),
          simulated: true,
        ),
      ),
    ));
    expect(find.text('Teşekkür ederiz!'), findsOneWidget);
    expect(find.textContaining('sim_1'), findsOneWidget);
    expect(find.text('Anonim bağışçı'), findsOneWidget);
    expect(find.textContaining('SİMÜLASYON'), findsOneWidget);
  });
}
