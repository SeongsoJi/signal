import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/services/auth_service.dart';
import 'chat_screen.dart'; // 같은 폴더에 있는 채팅방 화면 불러오기

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 현재 로그인한 내 ID 가져오기 (없으면 빈 문자열)
  String get _myUid => AuthService().currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("채팅 목록")),
      body: StreamBuilder<QuerySnapshot>(
        // 'participants' 배열에 내 ID가 포함된 방만 찾기
        stream: _db.collection('chat_rooms')
            .where('participants', arrayContains: _myUid)
            // .orderBy('last_time', descending: true) // 최신 대화 순
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text("아직 대화 목록이 없습니다."));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              String roomId = docs[index].id;

              // 상대방 ID 찾기 (참여자 목록에서 내가 아닌 사람)
              List participants = data['participants'];
              String otherUid = participants.firstWhere((uid) => uid != _myUid, orElse: () => "Unknown");

              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text("대화 상대 (ID: ${otherUid.substring(0, 3)}...)"),
                subtitle: Text(data['last_message'] ?? ''),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // 채팅방으로 이동
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        chatRoomId: roomId,
                        otherUserNickname: "상대방", // 닉네임은 추후 보완
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}