import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  log('App startup', name: 'idonce.main');
  runApp(const ProviderScope(child: idonceApp()));
}
