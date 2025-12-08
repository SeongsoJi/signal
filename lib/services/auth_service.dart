import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 현재 로그인된 유저 가져오기
  User? get currentUser => _auth.currentUser;

  // 구글 로그인 함수
  Future<UserModel?> signInWithGoogle() async {
    try {
      // 1. 구글 팝업 띄우기
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // 취소함

      // 2. 인증 정보 가져오기
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 6.x 버전 호환용 (accessToken, idToken 둘 다 사용)
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 3. 파이어베이스 로그인
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;

      if (user != null) {
        // 4. 로그인 성공하면 DB에 정보 저장
        UserModel newUser = UserModel(
          uid: user.uid,
          email: user.email!,
          nickname: user.displayName ?? '이름없음',
          profileImg: user.photoURL,
        );

        await _db.collection('users').doc(user.uid).set(
            newUser.toMap(), SetOptions(merge: true));

        return newUser;
      }
    } catch (e) {
      print("로그인 에러 발생: $e");
    }
    return null;
  }

  // 로그아웃
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  // [추가된 기능] 회원 탈퇴 (계정 삭제)
  // ★ 중요: 이 함수가 class 닫는 괄호 } 안에 있어야 합니다.
  Future<void> deleteAccount() async {
    User? user = _auth.currentUser;
    if (user == null) return;

    try {
      // 1. 데이터베이스에서 내 정보 지우기
      await _db.collection('active_users').doc(user.uid).delete();
      await _db.collection('users').doc(user.uid).delete();

      // 2. 구글 계정 인증 삭제
      await user.delete();
    } catch (e) {
      print("탈퇴 중 오류 발생: $e");
      rethrow; // 에러를 화면으로 던져줌
    }
  }
}