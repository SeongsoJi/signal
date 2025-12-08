import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/services/auth_service.dart';

class SignalService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final AuthService _auth = AuthService();

  // 1. 시그널 보내기 (서로 좋아하면 매칭, 아니면 비밀 전송)
  // 반환값: 매칭되면 ChatRoomID, 아니면 null 반환
  Future<String?> sendSignal(String toUid, String toName) async {
    final myUser = _auth.currentUser;
    if (myUser == null) return null;

    // A. 내가 이미 이 사람한테 보낸 적 있는지 확인 (중복 방지)
    final mySignal = await _db.collection('signals')
        .where('from_uid', isEqualTo: myUser.uid)
        .where('to_uid', isEqualTo: toUid)
        .get();

    if (mySignal.docs.isNotEmpty) {
      throw Exception("이미 마음을 표현했습니다!");
    }

    // B. [핵심] 상대방이 나한테 보낸 시그널이 있는지 확인! (설렘 포인트)
    final reverseSignal = await _db.collection('signals')
        .where('from_uid', isEqualTo: toUid) // 상대가 보낸거
        .where('to_uid', isEqualTo: myUser.uid) // 나한테
        .where('status', isEqualTo: 'sent') // 아직 매칭 전인 상태
        .get();

    if (reverseSignal.docs.isNotEmpty) {
      // ★★★ 매칭 성공! (상대방도 나를 좋아하고 있었음) ★★★

      // 1. 상대방의 시그널 상태를 'matched'로 변경
      await _db.collection('signals').doc(reverseSignal.docs.first.id).update({
        'status': 'matched',
      });

      // 2. 내 시그널도 'matched'로 바로 저장
      await _db.collection('signals').add({
        'from_uid': myUser.uid,
        'from_name': myUser.displayName ?? '알 수 없음',
        'to_uid': toUid,
        'to_name': toName,
        'status': 'matched', // 바로 매칭됨
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 3. 채팅방 생성
      String chatRoomId = await _createChatRoom(myUser.uid, toUid);
      return chatRoomId; // 매칭된 방 ID 리턴

    } else {
      // C. 짝사랑 (아직 상대는 모름) -> 그냥 'sent'로 저장하고 조용히 끝냄
      await _db.collection('signals').add({
        'from_uid': myUser.uid,
        'from_name': myUser.displayName ?? '알 수 없음',
        'to_uid': toUid,
        'to_name': toName,
        'status': 'sent', // 비밀 전송
        'timestamp': FieldValue.serverTimestamp(),
      });
      return null; // 매칭 안됨
    }
  }

  // 2. 매칭 성사 감지 리스너 (내가 보낸 시그널이 'matched'로 변하면 알림)
  // -> 상대방이 나중에 나를 좋아해서 매칭되었을 때, 나에게 알려주는 용도
  Stream<List<QueryDocumentSnapshot>> listenToMatches() {
    final myUser = _auth.currentUser;
    if (myUser == null) return Stream.empty();

    return _db.collection('signals')
        .where('from_uid', isEqualTo: myUser.uid) // 내가 보낸 것 중에
        .where('status', isEqualTo: 'matched') // 매칭된 것만 감시
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  // (내부 함수) 채팅방 만들기
  Future<String> _createChatRoom(String myUid, String otherUid) async {
    List<String> users = [myUid, otherUid];
    users.sort();
    String chatRoomId = "${users[0]}_${users[1]}";

    final chatDoc = await _db.collection('chat_rooms').doc(chatRoomId).get();
    if (!chatDoc.exists) {
      await _db.collection('chat_rooms').doc(chatRoomId).set({
        'participants': users,
        'created_at': FieldValue.serverTimestamp(),
        'last_message': '매칭이 성사되었습니다! 대화를 시작해보세요.',
        'last_time': FieldValue.serverTimestamp(),
      });
    }
    return chatRoomId;
  }
}