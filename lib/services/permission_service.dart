import 'package:permission_handler/permission_handler.dart';

class PermissionService {

  // 필수 권한을 한 번에 요청하는 함수
  Future<bool> requestPermissions() async {
    // 1. 요청할 권한 리스트 (위치, 블루투스 스캔, 연결 등)
    // 안드로이드 버전에 따라 필요한 권한들을 다 요청합니다.
    Map<Permission, PermissionStatus> statuses = await [
      Permission.location, // 위치
      Permission.bluetoothScan, // 주변 찾기 (Android 12+)
      Permission.bluetoothAdvertise, // 내 신호 보내기 (Android 12+)
      Permission.bluetoothConnect, // 연결하기 (Android 12+)
    ].request();

    // 2. 결과 확인 (하나라도 거절되면 false 반환)
    // 사용자가 팝업에서 '허용'을 눌렀는지 체크합니다.
    if (statuses.values.every((status) => status.isGranted)) {
      return true; // 모두 허용됨
    } else {
      // 거절된 경우
      return false;
    }
  }
}