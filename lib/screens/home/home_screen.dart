import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:herenow/services/auth_service.dart';
import 'package:herenow/services/permission_service.dart';
import 'package:herenow/services/location_service.dart';
import 'package:herenow/services/signal_service.dart';
import '../auth/login_screen.dart';
import '../chat/chat_screen.dart';
import '../chat/chat_list_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocationService _locationService = LocationService();
  final SignalService _signalService = SignalService();

  final TextEditingController _ootdController = TextEditingController();
  final TextEditingController _placeController = TextEditingController();

  bool _isCheckedIn = false;
  Position? _myPosition;
  StreamSubscription? _matchSubscription; // ★ 변수명 변경 (시그널X -> 매칭O)
  Timer? _heartbeatTimer;

  // 이미 알림을 띄운 매칭 ID 저장용 (중복 팝업 방지)
  final Set<String> _shownMatches = {};

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _listenForMatches(); // ★ 매칭 감시 시작
  }

  @override
  void dispose() {
    _matchSubscription?.cancel();
    _heartbeatTimer?.cancel();
    _ootdController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  void _checkPermissions() async {
    bool isGranted = await PermissionService().requestPermissions();
    if (isGranted) {
      _updateMyPosition();
    }
  }

  Future<void> _updateMyPosition() async {
    try {
      Position position = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          _myPosition = position;
        });
      }
    } catch (e) {
      print("위치 갱신 실패: $e");
    }
  }

  // --- [★ 수정된 로직: 매칭 성사 감지] ---
  // 내가 먼저 보냈는데, 나중에 상대방이 수락해서 매칭된 경우를 감지
  void _listenForMatches() {
    _matchSubscription = _signalService.listenToMatches().listen((docs) {
      for (var doc in docs) {
        // 이미 팝업 띄운 건 패스
        if (_shownMatches.contains(doc.id)) continue;

        var data = doc.data() as Map<String, dynamic>;

        // 팝업 띄우기 (매칭 성사!)
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          _shownMatches.add(doc.id); // 팝업 띄웠다고 표시
          _showMatchSuccessDialog(
              data['to_name'], // 상대방 이름
              data['to_uid']   // 상대방 UID
          );
        }
      }
    });
  }

  // ★ [NEW] 매칭 성공 축하 팝업
  void _showMatchSuccessDialog(String partnerName, String partnerUid) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("🎉 매칭 성공!"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.volunteer_activism, color: Colors.pink, size: 60),
              const SizedBox(height: 15),
              Text("축하합니다!\n'$partnerName' 님과 마음이 통했습니다.",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text("이제 대화를 시작할 수 있습니다.", style: TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("나중에"),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                // 채팅방 ID 생성 (이미 있으니 가져오기만 함)
                List<String> users = [AuthService().currentUser!.uid, partnerUid];
                users.sort();
                String chatRoomId = "${users[0]}_${users[1]}";

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      chatRoomId: chatRoomId,
                      otherUserNickname: partnerName,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent, foregroundColor: Colors.white),
              child: const Text("대화하기"),
            ),
          ],
        );
      },
    );
  }

  // --- [입장/퇴장 및 생존신고 로직] ---

  void _handleCheckIn() async {
    if (_ootdController.text.isEmpty || _placeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("모든 정보를 입력해주세요!")));
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await _locationService.enterVenue(_ootdController.text, _placeController.text);
      await _updateMyPosition();

      if (mounted) {
        Navigator.pop(context);
        setState(() {
          _isCheckedIn = true;
        });
        _startHeartbeat();
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("오류가 발생했습니다: $e")));
      }
    }
  }

  void _handleExit() async {
    _heartbeatTimer?.cancel();
    await _locationService.exitVenue();
    if (mounted) {
      setState(() {
        _isCheckedIn = false;
        _ootdController.clear();
        _placeController.clear();
      });
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(minutes: 3), (timer) {
      _locationService.updateHeartbeat();
    });
  }

  // --- [화면 UI 구성] ---

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text("지금, 여기"),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatListScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen())),
          )
        ],
      ),
      body: !_isCheckedIn
          ? _buildInputScreen(user)
          : _buildRadarScreen(),
    );
  }

  Widget _buildInputScreen(user) {
    return Padding(
      padding: const EdgeInsets.all(30.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("반갑습니다, ${user?.displayName}님!", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          const Text("지금 어디에 계신가요?", style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 30),

          TextField(
            controller: _placeController,
            decoration: InputDecoration(
              labelText: "현재 장소명",
              hintText: "예: 스타벅스 창가, 도서관 3열람실",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.place, color: Colors.blue),
            ),
          ),
          const SizedBox(height: 15),

          TextField(
            controller: _ootdController,
            decoration: InputDecoration(
              labelText: "오늘의 인상착의 (OOTD)",
              hintText: "예: 검은색 코트, 흰 모자",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.checkroom, color: Colors.deepPurple),
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _handleCheckIn,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
              child: const Text("입장하고 주변 찾아보기", style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarScreen() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.deepPurple.shade50,
            boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), spreadRadius: 1, blurRadius: 5, offset: const Offset(0, 2))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.radar, size: 16, color: Colors.deepPurple),
                    SizedBox(width: 5),
                    Text("주변 탐색 중 (반경 100m)", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                  ]),
                  const SizedBox(height: 4),
                  Text("${_placeController.text} | ${_ootdController.text}", style: const TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
              TextButton.icon(
                onPressed: _handleExit,
                icon: const Icon(Icons.exit_to_app, size: 18),
                label: const Text("퇴장하기"),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              )
            ],
          ),
        ),

        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _locationService.getNearbyUsers(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

              final allUsers = snapshot.data!;
              final myUid = AuthService().currentUser?.uid;
              const double maxDistance = 100.0;

              final nearbyUsers = allUsers.where((user) {
                if (user['uid'] == myUid) return false;
                if (_myPosition == null) return false;

                double distance = _locationService.getDistance(
                    _myPosition!.latitude, _myPosition!.longitude, user['latitude'], user['longitude']);
                user['distance'] = distance;

                if (user['timestamp'] != null) {
                  Timestamp ts = user['timestamp'];
                  DateTime lastActive = ts.toDate();
                  DateTime now = DateTime.now();
                  if (now.difference(lastActive).inMinutes > 10) return false;
                }

                return distance < maxDistance;
              }).toList();

              if (nearbyUsers.isEmpty) return _buildEmptyRadar();

              return LayoutBuilder(
                builder: (context, constraints) {
                  final radarRadius = (math.min(constraints.maxWidth, constraints.maxHeight) - 100) / 2;
                  final center = Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      _buildRadarRing(radarRadius, 1.0),
                      _buildRadarRing(radarRadius, 0.6),
                      _buildRadarRing(radarRadius, 0.2),
                      Container(
                        width: 20, height: 20,
                        decoration: BoxDecoration(color: Colors.deepPurple.withOpacity(0.3), shape: BoxShape.circle),
                        child: Center(child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.deepPurple, shape: BoxShape.circle))),
                      ),
                      ...List.generate(nearbyUsers.length, (index) {
                        final user = nearbyUsers[index];
                        double distanceRatio = (user['distance'] as double) / maxDistance;
                        double currentRadius = radarRadius * distanceRatio;

                        double angleStep = (2 * math.pi) / nearbyUsers.length;
                        double angle = index * angleStep;
                        double startOffset = -math.pi / 2;
                        double finalAngle = angle + startOffset;

                        double dx = center.dx + currentRadius * math.cos(finalAngle);
                        double dy = center.dy + currentRadius * math.sin(finalAngle);

                        return Positioned(
                          left: dx - 45,
                          top: dy - 45,
                          child: _buildUserBlip(user, user['distance'] as double, context),
                        );
                      }),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRadarRing(double maxRadius, double scale) {
    return Container(
      width: maxRadius * 2 * scale,
      height: maxRadius * 2 * scale,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.deepPurple.withOpacity(0.1), width: 1),
      ),
    );
  }

  Widget _buildEmptyRadar() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.radar, size: 100, color: Colors.grey.shade200),
          const SizedBox(height: 20),
          const Text("아직 근처에 입장한 사람이 없어요.", style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  // ★ [수정됨] 하트 누르면 즉시 매칭 체크
  Widget _buildUserBlip(Map<String, dynamic> user, double distance, BuildContext context) {
    return SizedBox(
      width: 90,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.3), blurRadius: 5)]),
                child: CircleAvatar(
                  radius: 24,
                  backgroundImage: user['photo_url'] != null ? NetworkImage(user['photo_url']) : null,
                  child: user['photo_url'] == null ? const Icon(Icons.person, color: Colors.grey) : null,
                ),
              ),
              GestureDetector(
                onTap: () async {
                  try {
                    // ★ 1. 시그널 보내기 시도
                    String? matchRoomId = await _signalService.sendSignal(user['uid'], user['nickname']);

                    if (context.mounted) {
                      // ★ 2. 결과에 따라 다른 반응
                      if (matchRoomId != null) {
                        // (2) 매칭 성공! -> 팝업 띄우기 (내가 2번째로 누른 경우)
                        _showMatchSuccessDialog(user['nickname'], user['uid']);
                      } else {
                        // (1) 매칭 안됨 (내가 1번째) -> 비밀 전송
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text("🤫 '${user['ootd']}' 님에게 마음을 전했습니다. (상대는 몰라요!)"),
                            backgroundColor: Colors.pinkAccent,
                            duration: const Duration(seconds: 2)
                        ));
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll("Exception: ", ""))));
                    }
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.2), blurRadius: 2)]),
                  child: const Icon(Icons.favorite, color: Colors.redAccent, size: 16),
                ),
              )
            ],
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1),
            ),
            child: Column(
              children: [
                Text(
                  user['place_name'] ?? '장소 미정',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.blueAccent),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  user['ootd'],
                  style: const TextStyle(fontSize: 10, color: Colors.black87),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text("${distance.toInt()}m", style: const TextStyle(fontSize: 9, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}