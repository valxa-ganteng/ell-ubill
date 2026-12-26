import 'package:ell_ubill/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('beranda hanya menawarkan buat dan gabung ruang', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const EllUbillApp());
    await tester.pump();
    expect(find.text('Buat ruang'), findsOneWidget);
    expect(find.text('Gabung dengan kode'), findsOneWidget);
  });
}
