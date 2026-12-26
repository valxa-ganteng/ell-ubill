import 'package:ell_ubill/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('brand dan avatar tampil', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [
      BrandMark(),
      Avatar(name: 'Ell'),
    ]))));
    expect(find.textContaining('ell'), findsOneWidget);
    expect(find.text('E'), findsOneWidget);
  });
}
