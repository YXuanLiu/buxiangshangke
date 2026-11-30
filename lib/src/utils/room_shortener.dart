/// 福建理工大学教室地点智能缩写工具，专为窄列周课表小方块设计，保证课程名与地点完整清晰显示
class RoomShortener {
  static String shorten(String raw) {
    if (raw.trim().isEmpty) return '';
    String s = raw
        .trim()
        .replaceAll('＃', '#')
        .replaceAll('－', '-')
        .replaceAll('—', '-')
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll(RegExp(r'\s+'), '');

    // 去掉括号内的附加说明，如 "(智慧教室)"、"(多媒体)"
    s = s.replaceAll(RegExp(r'\([^)]*\)'), '');

    // 常见校区与楼栋缩写
    s = s
        .replaceAll('旗山北校区', '北')
        .replaceAll('北校区', '北')
        .replaceAll('南校区', '南')
        .replaceAll('博学', '博')
        .replaceAll('博雅', '雅')
        .replaceAll('大教-', '大教')
        .replaceAll('大学物理实验中心', '大物实验')
        .replaceAll('大学物理实验', '大物实验')
        .replaceAll('工程训练中心', '工训')
        .replaceAll('#-', '-')
        .replaceAll('#', '');

    return s;
  }
}
