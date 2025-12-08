import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_screen.dart';

class SignalApp extends StatelessWidget {
  const SignalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Signal - 너에게 닿기를',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      // ★ 여기가 핵심! (로그인 상태를 실시간으로 감시)
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // 1. 아직 데이터 확인 중이면 로딩 화면
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          // 2. 유저 정보가 있다? -> 로그인 된 상태 -> 홈 화면
          if (snapshot.hasData) {
            return const HomeScreen();
          }

          // 3. 유저 정보가 없다? -> 로그인 안 된 상태 -> 로그인 화면
          return const LoginScreen();
        },
      ),
    );
  }
}