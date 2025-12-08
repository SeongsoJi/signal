import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // ★ 이 파일이 자동으로 만들어져 있어서 임포트 가능!
import 'app.dart';

void main() async {
  // 1. 플러터 엔진 초기화
  WidgetsFlutterBinding.ensureInitialized();

  // 2. 파이어베이스(서버) 초기화
  // 아까 만들어진 설정 파일(firebase_options.dart)을 읽어서 연결합니다.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const SignalApp());
}