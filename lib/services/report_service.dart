import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/services/auth_service.dart';

class ReportService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 신고하기 함수
  Future<void> reportUser({
    required String targetUid, // 신고할 사람 ID
    required String targetName, // 신고할 사람 이름
    required String reason, // 신고 사유
    required String chatRoomId, // 문제가 된 채팅방
  }) async {
    final myUser = AuthService().currentUser;
    if (myUser == null) return;

    // 'reports' 라는 곳에 신고장을 차곡차곡 쌓아둡니다.
    await _db.collection('reports').add({
      'reporter_uid': myUser.uid, // 신고한 사람 (나)
      'target_uid': targetUid, // 신고당한 사람
      'target_name': targetName,
      'reason': reason, // 예: 욕설, 비방
      'chat_room_id': chatRoomId,
      'timestamp': FieldValue.serverTimestamp(), // 신고 시간
      'status': 'pending', // 상태: 대기중 (관리자가 보고 처리함)
    });
  }
}