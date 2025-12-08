import 'package:flutter/material.dart';
import 'package:herenow/services/auth_service.dart'; // ★ 여기가 핵심! 주소를 herenow로 수정
import '../../screens/home/home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLoading = false; // 로딩 중인지 체크하는 변수

  void _handleGoogleLogin() async {
    setState(() => _isLoading = true); // 로딩 시작 (뺑뺑이 돌리기)

    // 1. AuthService를 불러와서 로그인 시도
    final user = await AuthService().signInWithGoogle();

    if (mounted) {
      setState(() => _isLoading = false); // 로딩 끝
    }

    if (user != null) {
      // 2. 로그인 성공! -> 홈 화면으로 이동 (뒤로가기 못하게 pushReplacement 사용)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      // 3. 실패 (취소하거나 에러)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('로그인에 실패했습니다. 다시 시도해주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 1. 로고 텍스트
            const Icon(Icons.favorite, size: 80, color: Colors.deepPurple),
            const SizedBox(height: 20),
            const Text(
              "Signal",
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurple,
                letterSpacing: 2.0,
              ),
            ),
            const Text(
              "너에게 닿기를",
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 80),

            // 2. 구글 로그인 버튼 (또는 로딩 표시)
            _isLoading
                ? const CircularProgressIndicator() // 로딩 중이면 뺑뺑이
                : ElevatedButton.icon(
              onPressed: _handleGoogleLogin,
              icon: const Icon(Icons.login),
              label: const Text("구글로 시작하기"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                elevation: 3,
                padding: const EdgeInsets.symmetric(
                    horizontal: 30, vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}