import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nonton.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Firebase belum tersambung: $error');
  }
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const EllUbillApp());
}

class EllUbillApp extends StatelessWidget {
  const EllUbillApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Ell & Ubill',
        debugShowCheckedModeBanner: false,
        theme: temaAplikasi(),
        home: const NontonPage(),
      );
}
