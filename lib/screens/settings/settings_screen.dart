import 'package:flutter/material.dart';
import 'package:herenow/services/auth_service.dart';
import 'package:herenow/services/location_service.dart'; // 퇴장 처리를 위해
import '../auth/login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("설정")),
      body: ListView(
        children: [
          const SizedBox(height: 20),

          // 1. 로그아웃
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.blue),
            title: const Text("로그아웃"),
            onTap: () async {
              // 퇴장 처리 후 로그아웃
              await LocationService().exitVenue();
              await AuthService().signOut();

              if (context.mounted) {
                // 로그인 화면으로 이동 (뒤로가기 불가)
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                );
              }
            },
          ),

          const Divider(),

          // 2. 회원 탈퇴 (가장 중요한 기능)
          ListTile(
            leading: const Icon(Icons.person_off, color: Colors.red),
            title: const Text("회원 탈퇴", style: TextStyle(color: Colors.red)),
            subtitle: const Text("계정과 모든 데이터가 삭제됩니다."),
            onTap: () {
              // 실수로 누를 수 있으니 한 번 물어보기
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("정말 탈퇴하시겠습니까?"),
                  content: const Text("탈퇴 시 모든 정보가 사라지며 복구할 수 없습니다."),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context), // 취소
                      child: const Text("취소"),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () async {
                        try {
                          Navigator.pop(context); // 팝업 닫기

                          // 탈퇴 로직 실행
                          await AuthService().deleteAccount();

                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("탈퇴가 완료되었습니다.")),
                            );
                            // 로그인 화면으로 강제 이동
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(builder: (_) => const LoginScreen()),
                                  (route) => false,
                            );
                          }
                        } catch (e) {
                          // 구글 보안상 재로그인이 필요할 수 있음
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("오류: 다시 로그인 후 시도해주세요.")),
                            );
                          }
                        }
                      },
                      child: const Text("탈퇴하기", style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}