import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // 1. 입장하기 (위치 + OOTD + 장소명 저장)
  Future<void> enterVenue(String ootd, String placeName) async {
    User? user = _auth.currentUser;
    if (user == null) return;

    // 현재 위치 가져오기
    Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    // active_users 컬렉션에 내 정보 저장
    await _db.collection('active_users').doc(user.uid).set({
      'uid': user.uid,
      'nickname': user.displayName ?? '익명',
      'photo_url': user.photoURL,
      'ootd': ootd,
      'place_name': placeName, // ★ 장소 이름 저장 필수!
      'latitude': position.latitude,
      'longitude': position.longitude,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // 2. 퇴장하기 (데이터 삭제)
  Future<void> exitVenue() async {
    User? user = _auth.currentUser;
    if (user == null) return;

    await _db.collection('active_users').doc(user.uid).delete();
  }

  // 3. 주변 유저 실시간 가져오기 (Stream)
  Stream<List<Map<String, dynamic>>> getNearbyUsers() {
    // 모든 활성 유저를 가져온 뒤, 거리 계산은 클라이언트(화면)에서 처리함
    return _db.collection('active_users').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => doc.data()).toList();
    });
  }

  // 4. 거리 계산 함수 (m 단위)
  double getDistance(double startLat, double startLng, double endLat, double endLng) {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }
  // ... 기존 코드 아래에 추가 ...

  // ★ [NEW] 생존 신고 (나 살아있어요!)
  // 내 접속 시간을 현재 시간으로 갱신합니다.
  Future<void> updateHeartbeat() async {
    User? user = _auth.currentUser;
    if (user == null) return;

    // active_users에 내 문서가 있는지 확인 후 업데이트
    final docRef = _db.collection('active_users').doc(user.uid);
    final doc = await docRef.get();

    if (doc.exists) {
      await docRef.update({
        'timestamp': FieldValue.serverTimestamp(), // 시간만 갱신
      });
      print(">>> 생존 신고 완료 (Heartbeat)");
    }
  }
}