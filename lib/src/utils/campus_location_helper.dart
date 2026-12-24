import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/glass_modal.dart';

/// 福建理工大学教学楼位置解析与多地图兼容导航
class CampusLocationInfo {
  final String campusName;
  final String buildingName;
  final String roomName;
  final String addressHint;
  final String searchKeyword;
  final double lat; // GCJ-02 纬度
  final double lng; // GCJ-02 经度

  const CampusLocationInfo({
    required this.campusName,
    required this.buildingName,
    required this.roomName,
    required this.addressHint,
    required this.searchKeyword,
    required this.lat,
    required this.lng,
  });
}

class CampusLocationHelper {
  /// 依据教务系统教室名与校区名智能识别具体校区、教学楼和导航坐标
  static CampusLocationInfo resolve(String rawRoom, {String campus = ''}) {
    final room = rawRoom.trim();
    final c = campus.trim();
    final combined = '$c $room';

    // 1. 鼓山校区
    if (combined.contains('鼓山')) {
      return CampusLocationInfo(
        campusName: '鼓山校区',
        buildingName: _extractBuilding(room, fallback: '鼓山校区教学楼'),
        roomName: room.isEmpty ? '鼓山校区' : room,
        addressHint: '福州市晋安区福马路 1188 号 · 福建理工大学鼓山校区',
        searchKeyword: '福建理工大学鼓山校区',
        lat: 26.0665,
        lng: 119.3738,
      );
    }

    // 2. 旗山南校区
    if (combined.contains('南区') ||
        combined.contains('南校区') ||
        combined.contains('旗山南') ||
        combined.contains('鳝溪') ||
        combined.contains('南教')) {
      final b = _extractBuilding(room, fallback: '旗山南校区教学区');
      return CampusLocationInfo(
        campusName: '旗山南校区',
        buildingName: b,
        roomName: room.isEmpty ? b : room,
        addressHint: '福州市闽侯县学府南路 69 号 · 福建理工大学旗山南校区',
        searchKeyword: '福建理工大学旗山南校区 $b',
        lat: 26.0176,
        lng: 119.2055,
      );
    }

    // 3. 旗山北校区典型楼栋精确匹配
    if (room.contains('博学')) {
      final numMatch = RegExp(r'博学[楼]?\s*([1-9])').firstMatch(room);
      final bName = numMatch != null ? '博学 ${numMatch.group(1)} 号楼' : '博学楼';
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: bName,
        roomName: room,
        addressHint: '旗山北校区中部主教学楼群（靠近大教室与中心广场）',
        searchKeyword: '福建理工大学旗山北校区 $bName',
        lat: 26.0268,
        lng: 119.2038,
      );
    }

    if (room.contains('大教')) {
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: '北区大教室',
        roomName: room,
        addressHint: '旗山北校区公共大教室区（紧邻博学楼群）',
        searchKeyword: '福建理工大学旗山北校区 大教室',
        lat: 26.0265,
        lng: 119.2044,
      );
    }

    if (room.contains('至真')) {
      final zone = RegExp(r'至真[楼]?\s*([A-Ea-e])').firstMatch(room)?.group(1);
      final bName = zone != null ? '至真楼 ${zone.toUpperCase()} 区' : '至真楼';
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: bName,
        roomName: room,
        addressHint: '旗山北校区教学实验综合楼群（A/B/C 分区相连）',
        searchKeyword: '福建理工大学旗山北校区 至真楼',
        lat: 26.0282,
        lng: 119.2022,
      );
    }

    if (room.contains('明理') || room.contains('笃行') || room.contains('琴南')) {
      final bName = room.contains('明理')
          ? '明理楼'
          : (room.contains('笃行') ? '笃行楼' : '琴南书院');
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: bName,
        roomName: room,
        addressHint: '旗山北校区教学与书院楼群（学府南路 33 号）',
        searchKeyword: '福建理工大学旗山北校区 $bName',
        lat: 26.0273,
        lng: 119.2051,
      );
    }

    if (room.contains('物理') ||
        room.contains('实验') ||
        room.contains('实训') ||
        room.contains('机房') ||
        room.contains('计算中心') ||
        room.contains('工程')) {
      final bName = _extractBuilding(room, fallback: '北区实验实训楼');
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: bName,
        roomName: room,
        addressHint: '旗山北校区实验与工程训练楼区',
        searchKeyword: '福建理工大学旗山北校区 $bName',
        lat: 26.0289,
        lng: 119.2032,
      );
    }

    if (room.contains('体育') ||
        room.contains('田径') ||
        room.contains('武术') ||
        room.contains('篮球') ||
        room.contains('排球') ||
        room.contains('羽毛球') ||
        room.contains('操场') ||
        room.contains('网球')) {
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: '北区体育馆 / 运动场',
        roomName: room,
        addressHint: '旗山北校区运动场馆区域',
        searchKeyword: '福建理工大学旗山北校区 体育馆',
        lat: 26.0297,
        lng: 119.2054,
      );
    }

    if (room.contains('图书馆') || room.contains('苍霞')) {
      return CampusLocationInfo(
        campusName: '旗山北校区',
        buildingName: '图书馆 / 苍霞区',
        roomName: room,
        addressHint: '旗山北校区中心地标图书馆附近',
        searchKeyword: '福建理工大学图书馆',
        lat: 26.0275,
        lng: 119.2036,
      );
    }

    // 4. 兜底匹配旗山北校区
    final fallbackBuilding = _extractBuilding(room, fallback: '旗山北校区教学楼');
    return CampusLocationInfo(
      campusName: c.isNotEmpty ? c : '旗山北校区',
      buildingName: fallbackBuilding,
      roomName: room.isEmpty ? '未指定教室' : room,
      addressHint: '福州市闽侯县学府南路 33 号 · 福建理工大学旗山校区',
      searchKeyword: '福建理工大学 $fallbackBuilding',
      lat: 26.0272,
      lng: 119.2039,
    );
  }

  static String _extractBuilding(String room, {required String fallback}) {
    if (room.isEmpty) return fallback;
    final cleaned = room
        .replaceAll(RegExp(r'^旗山[南北]?校区?'), '')
        .replaceAll(RegExp(r'^[南北]校区'), '')
        .trim();
    final m = RegExp(r'^([\u4e00-\u9fa5A-Za-z]+(?:[0-9]+号?楼|楼|馆|中心|场|区)?)')
        .firstMatch(cleaned);
    final candidate = m?.group(1)?.trim() ?? '';
    return candidate.length >= 2 ? candidate : fallback;
  }

  /// 高兼容性调起高德地图（未装则回退系统地图或网页高德）
  static Future<void> openAmap(
    BuildContext context,
    CampusLocationInfo info,
  ) async {
    final encodedName = Uri.encodeComponent(info.searchKeyword);
    final appUri = Uri.parse(
      'androidamap://navi?sourceApplication=buxiangshangke&poiname=$encodedName&lat=${info.lat}&lon=${info.lng}&dev=0&style=2',
    );
    final webUri = Uri.parse(
      'https://uri.amap.com/marker?position=${info.lng},${info.lat}&name=$encodedName&src=buxiangshangke&coordinate=gaode&callnative=1',
    );
    if (!await _tryLaunch(appUri)) {
      if (!await _tryLaunch(webUri) && context.mounted) {
        await openSystemGeo(context, info);
      }
    }
  }

  /// 高兼容性调起百度地图（未装则回退系统地图或网页版）
  static Future<void> openBaiduMap(
    BuildContext context,
    CampusLocationInfo info,
  ) async {
    final encodedName = Uri.encodeComponent(info.searchKeyword);
    final appUri = Uri.parse(
      'baidumap://map/marker?location=${info.lat},${info.lng}&title=$encodedName&content=${Uri.encodeComponent(info.roomName)}&coord_type=gcj02&src=edu.fjut.schedule.buxiangshangke',
    );
    final webUri = Uri.parse(
      'https://api.map.baidu.com/marker?location=${info.lat},${info.lng}&title=$encodedName&content=${Uri.encodeComponent(info.roomName)}&output=html&coord_type=gcj02',
    );
    if (!await _tryLaunch(appUri)) {
      if (!await _tryLaunch(webUri) && context.mounted) {
        await openSystemGeo(context, info);
      }
    }
  }

  /// 系统通用 geo: 地图导航（兼容所有自带地图与第三方地图）
  static Future<void> openSystemGeo(
    BuildContext context,
    CampusLocationInfo info,
  ) async {
    final q = Uri.encodeComponent(info.searchKeyword);
    final geoUri = Uri.parse('geo:${info.lat},${info.lng}?q=${info.lat},${info.lng}($q)');
    if (await _tryLaunch(geoUri)) return;
    final webFallback = Uri.parse(
      'https://uri.amap.com/marker?position=${info.lng},${info.lat}&name=$q',
    );
    if (!await _tryLaunch(webFallback) && context.mounted) {
      showGlassToast(
        context,
        '未检测到可用地图应用，请先安装地图或浏览器',
        icon: Icons.map_outlined,
      );
    }
  }

  static Future<bool> _tryLaunch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// 弹出统一毛玻璃教室位置与导航底部面板
  static Future<void> showRoomLocationSheet(
    BuildContext context, {
    required String room,
    String campus = '',
  }) async {
    final info = resolve(room, campus: campus);
    final scheme = Theme.of(context).colorScheme;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.location_on_rounded,
                      color: scheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                info.buildingName,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                info.campusName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '教室：${info.roomName}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.directions_walk_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        info.addressHint,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  openAmap(context, info);
                },
                icon: const Icon(Icons.navigation_rounded, size: 18),
                label: const Text(
                  '高德地图一键导航',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        openBaiduMap(context, info);
                      },
                      icon: const Icon(Icons.map_outlined, size: 17),
                      label: const Text('百度地图', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        openSystemGeo(context, info);
                      },
                      icon: const Icon(Icons.explore_outlined, size: 17),
                      label: const Text('系统默认地图', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
