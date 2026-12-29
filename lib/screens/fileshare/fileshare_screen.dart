import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/file_transfer.dart';
import '../../services/service_factory.dart';
import '../../services/session_cache.dart';
import '../../services/student_info_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/mascot_sticker.dart';
import '../../widgets/pressable.dart';
import '../../widgets/top_banner.dart';
import 'fileshare_colors.dart';
import 'masked_name.dart';
import 'received_file.dart';
import 'widgets/incoming_offer_dialog.dart';
import 'widgets/peer_row.dart';
import 'widgets/radar_view.dart';
import 'widgets/received_file_row.dart';

/// "파일공유" 화면(v7) — 우진이의 하루 v7 시안 43~45(꺼짐/주변 탐색 중/받은
/// 파일 있음)를 따라 겉모양만 다시 짰다. 제목과
/// 본문은 [_enabled]/[_receivedFiles] 두 상태값만으로 3가지로 갈린다 —
/// 새 상태값을 따로 만들지 않았다:
/// - 꺼짐: "주변 친구와 자료 주고받기" + 빈 받은 파일 안내
/// - 켜짐 + 받은 파일 0개: "주변에서 찾는 중이에요" + 레이더 + 발견된 사람 목록
/// - 받은 파일 ≥1개: "받은 파일 N개" + 검색창 + 받은 파일 목록(꺼져 있어도 유지)
///
/// *** 중요: "기기가 알아서 블루투스로 찾아줌"은 구현하지 않는다 ***
/// 이 디자인은 안드로이드 시스템의 "근처 공유"(Nearby Share)를 그대로 본뜬
/// 화면이다 — 그 기능 자체(블루투스/Wi-Fi Direct로 임의 기기를 자동 탐색)는
/// OS 네이티브 전용이라 일반 앱이 그대로 재현할 수 없다. 대신 **"사용중"
/// 토글은 같은 와이파이 안에서 서로를 찾는 실제 기능으로 동작한다**
/// (mDNS/DNS-SD, [nsd] 패키지) — 토글을 켜면 내 기기를 광고하는 동시에
/// 같은 와이파이의 다른 사람들을 찾는다. 블루투스가 아니라 **같은
/// 와이파이에 있어야만** 서로 보인다는 점이 실제 "근처 공유"와 다르다.
/// iOS는 이 기능을 처음 쓸 때 "로컬 네트워크에서 기기를 찾으려고 합니다"
/// 권한 팝업이 한 번 뜬다(iOS 정책, 앱에서 막을 수 없음).
///
/// 광고 이름은 같은 와이파이의 누구에게나 보이므로 실명·학번 전체를
/// 내보내지 않는다 — "내 정보"의 이름을 가리고 학번 끝 4자리만 붙인
/// "조*돈 · 1234"([maskedPeerLabel])를 쓴다. 이름을 못 가져오면(로그인 정보
/// 없음, 조회 실패) 임의 번호가 붙은 [_deviceLabel]("우진이의 하루 - 1234")로
/// 대신한다. 상대 목록에는 광고된 이름을 그대로 보여준다.
///
/// **찾은 사람과 직접 주고받기**: 켜면 받는 창구([FileTransferServer])를
/// 열고 그 실제 번호를 광고한다. 사람별 "보내기"는 파일을 골라 그
/// 사람에게 바로 보내고([sendFile]), 받는 쪽은 "받기/거절" 창
/// ([showIncomingOfferDialog])에서 수락해야만 저장된다. 받은 파일은 아래
/// "받은 파일" 목록에 같이 쌓인다. 아래의 OS 공유 시트/공유 수신은 이와
/// 별개로 그대로 동작한다(하단 "내 파일 보내기" 버튼, 다른 앱에서 받기).
///
/// **보내기/받기는 실제로 동작한다**(둘 다 사용자 요청으로 추가):
/// - 보내기: [FilePicker]로 기기에서 파일을 고르면, OS가 원래 제공하는
///   "공유하기" 시트([SharePlus])로 넘긴다 — 그 시트 안에 블루투스 공유/
///   AirDrop/카카오톡 등 실제 전송 수단이 이미 다 있어서, 앱이 직접 기기를
///   찾지 않고도 진짜로 파일을 보낼 수 있다.
/// - 받기: 다른 앱의 "공유하기" 메뉴에서 이 앱(우진이의 하루)을 고르면
///   [ReceiveSharingIntent]가 그 파일을 실제로 받아 아래 목록에 띄운다.
///   받은 파일의 용량은 실제 파일 크기([File.length])를 읽어 보여주고,
///   받은 시각도 받은 순간을 기록해 "방금"/"N분 전"으로 보여준다 — 둘 다
///   지어낸 값이 아니다. 다만 "보낸 사람 이름"은 공유 수신 데이터 자체에
///   없어서 표시하지 않는다. **받기는 안드로이드 전용이다** — iOS는 별도
///   Xcode Share Extension 타겟을 새로 만들어야 받을 수 있는데, 그건 Xcode
///   프로젝트 조작이 필요해서 이 환경에서 만들고 빌드 검증할 방법이 없다
///   (iOS에서는 조용히 안 받아질 뿐 크래시는 안 난다).
///
/// "파일명 검색"은 여전히 가짜 UI다.
class FileShareScreen extends StatefulWidget {
  const FileShareScreen({super.key, this.userId2, this.studentInfoService});

  /// 포털 로그인으로 얻은 본인 SSO uid — "내 정보"에서 이름·학번을 읽는 데 쓴다.
  final String? userId2;

  /// 테스트에서 가짜 서비스를 넣기 위한 옵션.
  final StudentInfoServiceBase? studentInfoService;

  @override
  State<FileShareScreen> createState() => _FileShareScreenState();
}

class _FileShareScreenState extends State<FileShareScreen> {
  // mDNS 서비스 타입("_라벨._tcp") — 라벨은 영문/숫자/하이픈만, 1~15자여야
  // 한다(nsd 패키지 규칙).
  static const _serviceType = '_daejinshare._tcp';
  // 데모 목록 전용 값 — 실제 광고는 받는 창구가 연 번호를 쓴다.
  static const _placeholderPort = 52525;

  bool _enabled = false;
  final _searchController = TextEditingController();

  // TEMP: 화면 미리보기용 임시 데모 스위치(사용자 요청) — 받은 파일이 있으면
  // 레이더 화면보다 우선 보이는 실제 로직(showRadar) 때문에 둘을 동시에
  // true로 두면 레이더를 못 본다. 지금은 "주변 사람" 쪽을 보기로 해서
  // 받은 파일 데모는 꺼뒀다. 나중에 지울 것 — 둘 다 실제 데이터 아님.
  static const bool _kShowReceivedFilesDemo = false;
  static const bool _kShowNearbyPeersDemo = false;

  // TEMP: 실제 공유 수신 없이도 "받은 파일" 상태를 바로 볼 수 있게 넣어둔
  // 임시 데모 데이터. 나중에 지울 것 — 실제로 받은 파일이 아님.
  final List<ReceivedFile> _receivedFiles = _kShowReceivedFilesDemo
      ? [
          ReceivedFile(
            file: SharedMediaFile(
              path: '/tmp/자료구조_3주차.pdf',
              type: SharedMediaType.file,
            ),
            receivedAt: DateTime.now(),
          )..sizeBytes = 2516582,
          ReceivedFile(
            file: SharedMediaFile(
              path: '/tmp/이산수학_요약.docx',
              type: SharedMediaType.file,
            ),
            receivedAt: DateTime.now().subtract(const Duration(minutes: 10)),
          )..sizeBytes = 870400,
        ]
      : [];

  // TEMP: 실제로 같은 와이파이에서 찾아낸 사람이 없어도 "주변 사람" 레이더
  // 화면을 바로 볼 수 있게 넣어둔 임시 데모 데이터. 나중에 지울 것 — 실제로
  // 발견된 사람이 아니다(실제 발견 이름은 mDNS 광고 이름 그대로만 보여줄 수
  // 있다는 점은 클래스 문서 참고).
  static final List<nsd.Service> _demoNearbyPeers = [
    nsd.Service(name: '김지아', type: _serviceType, port: _placeholderPort),
    nsd.Service(name: '이현우', type: _serviceType, port: _placeholderPort),
    nsd.Service(name: '박수민', type: _serviceType, port: _placeholderPort),
  ];

  StreamSubscription<List<SharedMediaFile>>? _mediaStreamSub;

  /// 같은 와이파이에 내 기기를 알릴 이름. 여러 명이 동시에 테스트해도
  /// 구분되게 임의 번호를 붙인다. 세션 동안 고정.
  late final String _deviceLabel = '우진이의 하루 - ${Random().nextInt(9000) + 1000}';

  /// 실제로 광고 중인 내 이름(받는 사람의 "받을까요?" 창에도 이 이름이 뜬다).
  String get _myName => _registration?.service.name ?? _deviceLabel;

  /// "조*돈 · 1234"를 만든다. "내 정보"는 홈에서 이미 불러와 캐시에 있는 게
  /// 보통이라 대개 네트워크 요청 없이 끝난다. 못 만들면 [_deviceLabel].
  Future<String> _resolveAdvertisedName() async {
    final userId2 = widget.userId2;
    if (userId2 == null) return _deviceLabel;
    try {
      final info = await SessionCache.getStudentInfo(
        widget.studentInfoService ?? ServiceFactory.studentInfo(),
        userId2: userId2,
      ).timeout(const Duration(seconds: 8));
      return maskedPeerLabel(name: info.name, studentId: info.studentId) ??
          _deviceLabel;
    } catch (e) {
      debugPrint('[FileShare] 내 정보 조회 실패, 임시 이름 사용: $e');
      return _deviceLabel;
    }
  }

  nsd.Registration? _registration;
  nsd.Discovery? _discovery;

  /// 다른 기기가 파일을 보내 올 받는 창구. 켜져 있는 동안만 열려 있다.
  FileTransferServer? _transferServer;

  /// "받기/거절" 창이 떠 있는지. 한 번에 하나만 묻고, 그동안 온 다른
  /// 요청은 바로 거절한다(창이 겹치면 시간 초과로 엉뚱한 창이 닫힐 수 있음).
  bool _offerDialogOpen = false;

  /// 사람(광고 이름)별 보내기 진행률. 0은 상대 수락 대기 중.
  final Map<String, double> _sendProgress = {};

  @override
  void initState() {
    super.initState();
    _loadInitialSharedFiles();
    _mediaStreamSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (files) => _addReceivedFiles(files),
      onError: (Object e) => debugPrint('[FileShare] 공유 스트림 오류: $e'),
    );
    // TEMP: 데모용 받은 파일 목록이 실제로 존재하는 파일을 가리키게
    // 만들어둔다 — 그래야 "다운로드"를 눌러도 실패하지 않는다.
    unawaited(_materializeDemoFiles());
  }

  Future<void> _materializeDemoFiles() async {
    try {
      for (final entry in _receivedFiles) {
        final size = entry.sizeBytes;
        if (size == null) continue;
        await File(entry.file.path).writeAsBytes(List<int>.filled(size, 0));
      }
    } catch (e) {
      debugPrint('[FileShare] 데모 파일 생성 실패: $e');
    }
  }

  /// 앱이 꺼져 있다가 "공유하기"로 실행됐을 때 받은 파일(있다면)을 불러온다.
  Future<void> _loadInitialSharedFiles() async {
    try {
      final files = await ReceiveSharingIntent.instance.getInitialMedia();
      if (!mounted || files.isEmpty) return;
      _addReceivedFiles(files);
      await ReceiveSharingIntent.instance.reset();
    } catch (e) {
      debugPrint('[FileShare] 초기 공유 파일 조회 실패: $e');
    }
  }

  /// 새로 받은 파일을 받은 시각과 함께 목록 맨 앞에 바로 쌓는다. 실제
  /// 용량은 조회가 느리거나(큰 파일) 실패할 수 있어 목록 표시를 막지
  /// 않도록 뒤이어 따로 채운다([_fillSize]).
  void _addReceivedFiles(List<SharedMediaFile> files) {
    final now = DateTime.now();
    final entries = files
        .map((file) => ReceivedFile(file: file, receivedAt: now))
        .toList();
    if (!mounted) return;
    setState(() => _receivedFiles.insertAll(0, entries));
    for (final entry in entries) {
      unawaited(_fillSize(entry));
    }
  }

  Future<void> _fillSize(ReceivedFile entry) async {
    try {
      final size = await File(entry.file.path).length();
      if (!mounted) return;
      setState(() => entry.sizeBytes = size);
    } catch (e) {
      debugPrint('[FileShare] 파일 용량 조회 실패: $e');
    }
  }

  void _setEnabled(bool enabled) {
    setState(() => _enabled = enabled);
    // 꺼져 있을 땐 광고/탐색을 돌릴 이유가 없어(배터리 낭비) 켤 때만
    // 시작하고 끌 때 반드시 멈춘다.
    if (enabled) {
      _startAdvertisingAndDiscovery();
    } else {
      _stopAdvertisingAndDiscovery();
    }
  }

  /// 같은 와이파이에 내 기기를 광고하는 동시에, 그 와이파이의 다른
  /// 기기들을 찾기 시작한다. 권한 거부/네트워크 문제 등으로 실패하면
  /// 토글을 다시 꺼진 상태로 되돌리고 이유를 스낵바로 보여준다.
  Future<void> _startAdvertisingAndDiscovery() async {
    nsd.Registration? registration;
    final server = FileTransferServer(
      saveDirectory: Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}daejinshare_inbox',
      ),
      onOffer: _onIncomingOffer,
      onReceived: _onTransferReceived,
    );
    // 바로 기록해 둔다 — 등록이 끝나기 전에 토글을 꺼도
    // [_stopAdvertisingAndDiscovery]가 이 창구를 닫을 수 있게.
    _transferServer = server;
    try {
      await server.start();
      final advertisedName = await _resolveAdvertisedName();
      registration = await nsd.register(
        nsd.Service(
          name: advertisedName,
          type: _serviceType,
          port: server.port,
        ),
      );
      final discovery = await nsd.startDiscovery(_serviceType);
      discovery.addListener(_onDiscoveryChanged);
      // 화면이 닫혔거나 그사이 토글을 꺼서 창구가 이미 치워졌으면 방금
      // 시작한 광고/탐색도 바로 거둔다.
      if (!mounted || !identical(_transferServer, server)) {
        discovery.removeListener(_onDiscoveryChanged);
        await nsd.unregister(registration);
        await nsd.stopDiscovery(discovery);
        await server.stop();
        return;
      }
      setState(() {
        _registration = registration;
        _discovery = discovery;
      });
    } catch (e) {
      if (identical(_transferServer, server)) _transferServer = null;
      await server.stop();
      // 광고(register)는 성공했는데 그다음 탐색 시작이 실패하면, 광고만
      // 켜진 채로 방치되지 않도록 반드시 등록을 해제한다 — 안 그러면
      // 꺼짐으로 보이는 화면 뒤에서 계속 다른 사람에게 광고되는 상태가
      // 남는다.
      if (registration != null) {
        try {
          await nsd.unregister(registration);
        } catch (_) {
          // 등록 해제 실패는 원래 에러(아래 스낵바)를 가릴 필요 없이 무시.
        }
      }
      if (!mounted) return;
      setState(() => _enabled = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('주변 탐색을 시작하지 못했어요: $e')));
    }
  }

  Future<void> _stopAdvertisingAndDiscovery() async {
    final registration = _registration;
    final discovery = _discovery;
    final server = _transferServer;
    _registration = null;
    _discovery = null;
    _transferServer = null;
    discovery?.removeListener(_onDiscoveryChanged);
    if (server != null) {
      try {
        await server.stop();
      } catch (e) {
        debugPrint('[FileShare] 받는 창구 닫기 실패: $e');
      }
    }
    if (registration != null) {
      try {
        await nsd.unregister(registration);
      } catch (e) {
        debugPrint('[FileShare] 광고 중지 실패: $e');
      }
    }
    if (discovery != null) {
      try {
        await nsd.stopDiscovery(discovery);
      } catch (e) {
        debugPrint('[FileShare] 탐색 중지 실패: $e');
      }
    }
  }

  Future<bool> _onIncomingOffer(FileOffer offer) async {
    if (!mounted || _offerDialogOpen) return false;
    _offerDialogOpen = true;
    try {
      return await showIncomingOfferDialog(context, offer);
    } finally {
      _offerDialogOpen = false;
    }
  }

  void _onTransferReceived(ReceivedTransfer transfer) {
    if (!mounted) return;
    final entry = ReceivedFile(
      file: SharedMediaFile(
        path: transfer.file.path,
        type: SharedMediaType.file,
      ),
      receivedAt: DateTime.now(),
    )..sizeBytes = transfer.offer.sizeBytes;
    setState(() => _receivedFiles.insert(0, entry));
    showTopBanner(
      context,
      title: '파일을 받았어요',
      message: transfer.offer.fileName,
      icon: Icons.download_done,
    );
  }

  /// 파일을 골라 [peer]에게 바로 보낸다. 상대가 수락할 때까지 기다린 뒤
  /// 내용을 보내고, 결과는 위쪽 배너로 알린다.
  Future<void> _sendToPeer(nsd.Service peer) async {
    final key = peer.name ?? '';
    final host = peer.host;
    final port = peer.port;
    if (host == null || port == null) {
      showTopBanner(
        context,
        title: '보낼 수 없어요',
        message: '상대 기기 주소를 아직 못 찾았어요. 잠시 뒤 다시 해 주세요.',
      );
      return;
    }

    final PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile();
    } catch (e) {
      if (!mounted) return;
      showTopBanner(context, title: '파일을 선택하지 못했어요', message: '$e');
      return;
    }
    final path = picked?.path;
    if (picked == null || path == null || !mounted) return;

    setState(() => _sendProgress[key] = 0);
    var lastPercent = -1;
    try {
      await sendFile(
        host: await resolvePeerHost(host),
        port: port,
        file: File(path),
        fileName: picked.name,
        senderName: _myName,
        onProgress: (sent, total) {
          // 조각마다 다시 그리지 않고 1% 바뀔 때만 그린다.
          final percent = total == 0 ? 100 : sent * 100 ~/ total;
          if (percent == lastPercent || !mounted) return;
          lastPercent = percent;
          setState(() => _sendProgress[key] = max(percent, 1) / 100);
        },
      );
      if (!mounted) return;
      showTopBanner(
        context,
        title: '보냈어요',
        message: '${picked.name} → $key',
        icon: Icons.check,
      );
    } on FileTransferException catch (e) {
      if (!mounted) return;
      showTopBanner(context, title: '보내지 못했어요', message: _failureText(e));
    } finally {
      if (mounted) setState(() => _sendProgress.remove(key));
    }
  }

  static String _failureText(FileTransferException e) {
    switch (e.failure) {
      case FileTransferFailure.declined:
        return '상대가 거절했거나 답하지 않았어요.';
      case FileTransferFailure.tooLarge:
        return '파일이 너무 커요(최대 200MB).';
      case FileTransferFailure.network:
        return '상대 기기에 연결하지 못했어요. 같은 와이파이인지 확인해 주세요.';
      case FileTransferFailure.rejected:
        return '전송 중 문제가 생겼어요. 다시 시도해 주세요.';
    }
  }

  void _onDiscoveryChanged() {
    if (mounted) setState(() {});
  }

  /// 탐색된 서비스 중 내 기기 자신을 뺀 목록(같은 와이파이의 다른 사람들).
  List<nsd.Service> get _discoveredPeers {
    final real = (_discovery?.services ?? const [])
        .where((s) => s.name != _myName)
        .toList();
    return _kShowNearbyPeersDemo ? [..._demoNearbyPeers, ...real] : real;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mediaStreamSub?.cancel();
    _stopAdvertisingAndDiscovery();
    super.dispose();
  }

  /// 기기에서 파일을 고른 뒤 OS의 실제 "공유하기" 시트로 넘긴다. 취소/실패는
  /// 조용히 처리하되(사용자가 그냥 마음을 바꾼 흔한 경우), 공유 시트 자체를
  /// 못 띄운 경우에만 스낵바로 알린다.
  Future<void> _sendFile() async {
    final PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('파일을 선택하지 못했어요: $e')));
      return;
    }
    if (picked == null) return; // 사용자가 선택 창을 취소함.

    try {
      await SharePlus.instance.share(ShareParams(files: [picked.xFile]));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('공유 시트를 열지 못했어요: $e')));
    }
  }

  /// 받은 파일(지금은 임시 캐시 폴더에만 있는 상태)을 원하는 곳에 저장할
  /// 수 있게 OS "공유하기" 시트로 넘긴다 — [SharePlus]가 iOS에서는 "파일에
  /// 저장"을, 안드로이드에서는 공유 대상 앱들을 보여준다. 앱이 자체
  /// 다운로드 폴더를 만들어 직접 파일을 복사하는 기능은 아직 없다.
  Future<void> _downloadFile(ReceivedFile entry) async {
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(entry.file.path)]),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('파일을 저장하지 못했어요: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final peers = _enabled ? _discoveredPeers : const <nsd.Service>[];
    final hasReceived = _receivedFiles.isNotEmpty;
    // 켜져 있고 받은 파일이 아직 없을 때만 레이더 화면을 보여준다 — 받은
    // 파일이 생기면(꺼졌더라도) 그쪽이 더 쓸모 있어서 우선한다.
    final showRadar = _enabled && !hasReceived;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 마스코트를 화면 오른쪽 기준으로 놓으려고 Stack을 화면 폭만큼 편다.
              SizedBox(
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                          child: Pressable.icon(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: AppColors.cardShadow,
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new,
                                color: AppColors.textStrong,
                                size: 15,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.greenSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '파일공유',
                                  style: TextStyle(
                                    color: AppColors.green,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _titleFor(
                                  enabled: _enabled,
                                  receivedCount: _receivedFiles.length,
                                ),
                                style: const TextStyle(
                                  color: AppColors.textStrong,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.04,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 34),
                      ],
                    ),
                    const Positioned(
                      top: 25,
                      right: 9,
                      child: MascotSticker(width: 97, angle: 0.14),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(36),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x0F000000),
                        offset: Offset(0, -4),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      22,
                      18,
                      16 + MediaQuery.of(context).padding.bottom,
                    ),
                    children: [
                      _buildStatusCard(peers.length),
                      const SizedBox(height: 14),
                      if (showRadar)
                        ..._buildDiscoverySection(peers)
                      else
                        ..._buildReceivedFilesSection(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _titleFor({required bool enabled, required int receivedCount}) {
    if (receivedCount > 0) return '받은 파일\n$receivedCount개';
    if (enabled) return '주변에서\n찾는 중이에요';
    return '주변 친구와\n자료 주고받기';
  }

  Widget _buildStatusCard(int peerCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _enabled ? AppColors.greenSoft : AppColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _enabled ? AppColors.green : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.wifi_tethering_rounded,
                  color: _enabled ? Colors.white : AppColors.green,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _enabled ? '사용 중' : '사용 안 함',
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      _enabled ? '주변에 내가 보이는 중이에요' : '꺼져 있어요',
                      style: const TextStyle(
                        color: AppColors.textSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _enabled,
                activeTrackColor: AppColors.greenSoft,
                activeThumbColor: AppColors.green,
                inactiveThumbColor: Colors.white,
                inactiveTrackColor: AppColors.checkLine,
                trackOutlineColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                onChanged: _setEnabled,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 1,
            color: _enabled ? statusDividerOn : statusDividerOff,
          ),
          const SizedBox(height: 12),
          Text(
            _enabled
                ? '주변 사람 $peerCount명이 발견됐어요.'
                : '파일공유 기능을 활성화하면 발견된 사람이 여기 떠요.',
            style: const TextStyle(color: AppColors.textBody, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSendButton() {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: _enabled ? AppColors.cardShadow : null,
      ),
      child: Pressable.effect(
        enabled: _enabled,
        pressedScale: 0.97,
        child: ElevatedButton.icon(
          onPressed: _enabled ? _sendFile : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.green,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.fillDisabled,
            disabledForegroundColor: AppColors.textMuted,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.ios_share_rounded, size: 17),
          label: const Text(
            '내 파일 보내기',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  // ── 레이더(켜짐 + 받은 파일 0개) ────────────────────────────────────

  List<Widget> _buildDiscoverySection(List<nsd.Service> peers) {
    if (peers.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Text(
            '아직 발견된 사람이 없어요.\n상대방도 파일공유 기능을 활성화해야 보여요!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSub,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _buildSendButton(),
      ];
    }

    return [
      SizedBox(height: 150, child: RadarView(peers: peers)),
      const SizedBox(height: 14),
      const Padding(
        padding: EdgeInsets.fromLTRB(4, 2, 4, 0),
        child: Text(
          '주변 사람',
          style: TextStyle(
            color: AppColors.textSub,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      for (var i = 0; i < peers.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: PeerRow(
            peer: peers[i],
            color: AppColors.greenSoft,
            onSend: () => _sendToPeer(peers[i]),
            progress: _sendProgress[peers[i].name ?? ''],
          ),
        ),
      const SizedBox(height: 14),
      _buildSendButton(),
    ];
  }

  // ── 받은 파일 목록(꺼짐 또는 받은 파일 ≥1개) ─────────────────────────

  List<Widget> _buildReceivedFilesSection() {
    final query = _searchController.text.trim();
    final files = query.isEmpty
        ? _receivedFiles
        : _receivedFiles
              .where(
                (f) =>
                    _fileNameFromPath(f.file.path)
                        .toLowerCase()
                        .contains(query.toLowerCase()),
              )
              .toList();

    final search = Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(color: AppColors.textStrong, fontSize: 14),
        decoration: const InputDecoration(
          icon: Icon(
            Icons.search_rounded,
            color: AppColors.textMuted,
            size: 19,
          ),
          hintText: '파일명 검색',
          hintStyle: TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );

    // v7 시안: 받은 파일이 없으면 보내기 버튼 아래에 빈 안내를, 있으면 목록
    // 아래에 보내기 버튼을 둔다.
    if (files.isEmpty) {
      return [
        search,
        const SizedBox(height: 14),
        _buildSendButton(),
        const SizedBox(height: 33),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.fill,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.inbox_rounded,
                  color: AppColors.textMuted,
                  size: 27,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                query.isEmpty ? '아직 받은 파일이 없어요' : '검색 결과가 없어요',
                style: const TextStyle(
                  color: AppColors.textBody,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ];
    }

    return [
      search,
      for (final file in files)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ReceivedFileRow(
            entry: file,
            onDownload: () => _downloadFile(file),
          ),
        ),
      const SizedBox(height: 14),
      _buildSendButton(),
    ];
  }

  String _fileNameFromPath(String path) {
    final idx = path.lastIndexOf('/');
    return idx == -1 ? path : path.substring(idx + 1);
  }
}
