import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/services/auth_service.dart';
import 'package:herenow/services/report_service.dart'; // 신고 서비스

class ChatScreen extends StatefulWidget {
  final String chatRoomId; // 채팅방 ID
  final String otherUserNickname; // 상대방 이름

  const ChatScreen({
    super.key,
    required this.chatRoomId,
    required this.otherUserNickname
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  // 현재 내 ID 가져오기 (없으면 빈 문자열)
  String get _myUid => AuthService().currentUser?.uid ?? '';

  // 메시지 전송
  void _sendMessage() async {
    if (_msgController.text.isEmpty) return;

    String msg = _msgController.text;
    _msgController.clear();

    // 1. 메시지 저장
    await _db.collection('chat_rooms')
        .doc(widget.chatRoomId)
        .collection('messages')
        .add({
      'sender_uid': _myUid,
      'text': msg,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // 2. 채팅방 정보 업데이트 (마지막 메시지 표시용)
    await _db.collection('chat_rooms').doc(widget.chatRoomId).update({
      'last_message': msg,
      'last_time': FieldValue.serverTimestamp(),
    });
  }

  // 신고 팝업
  void _showReportDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("🚨 사용자 신고"),
          content: const Text("이 사용자를 신고하시겠습니까?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("취소", style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _showReasonDialog();
              },
              child: const Text("신고하기", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  // 신고 사유 선택
  void _showReasonDialog() {
    final List<String> reasons = ["욕설/비방", "성적인 희롱", "스팸/광고", "기타"];
    showDialog(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text("신고 사유 선택"),
          children: reasons.map((reason) {
            return SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text(reason),
              onPressed: () async {
                Navigator.pop(context);
                await ReportService().reportUser(
                  targetUid: "opponent_uid",
                  targetName: widget.otherUserNickname,
                  reason: reason,
                  chatRoomId: widget.chatRoomId,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("신고가 접수되었습니다.")),
                  );
                }
              },
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.otherUserNickname),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'report') _showReportDialog();
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.report_problem, color: Colors.red),
                    SizedBox(width: 10),
                    Text("신고하기", style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _db.collection('chat_rooms')
                  .doc(widget.chatRoomId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                var docs = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    var data = docs[index].data() as Map<String, dynamic>;
                    bool isMe = data['sender_uid'] == _myUid;

                    return Container(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.deepPurple[100] : Colors.grey[200],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(data['text'] ?? ''),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    decoration: const InputDecoration(
                      hintText: "메시지 입력...",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}