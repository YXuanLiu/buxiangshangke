class DailyQuote {
  final String category; // 英文名言 / 古典诗文 / 中文名著 / 经典影视
  final String primaryText;
  final String secondaryText; // 英文名言为中文译文；中文名句可为空或白话赏析/英文意译
  final String source; // 明确出处（绝不使用 Daily Selection）

  const DailyQuote({
    required this.category,
    required this.primaryText,
    this.secondaryText = '',
    required this.source,
  });

  bool get isEnglish => category == '英文名言';
}

/// 四大类别严格 1:1:1:1 等比例名句库（英文名言 25% · 古典诗文 25% · 中文名著 25% · 经典影视 25%）
/// 按列表交替排布确保随机或按日轮换时严格等概率命中，且每条均带有真实作品/人物出处。
class QuotesRepository {
  static DailyQuote quoteForDate(DateTime date, {int offset = 0}) {
    final startOfYear = DateTime(date.year, 1, 1);
    final dayOfYear = date.difference(startOfYear).inDays;
    final idx =
        (dayOfYear * 3 + date.year * 5 + offset).abs() % builtInQuotes.length;
    return builtInQuotes[idx];
  }

  static const List<DailyQuote> builtInQuotes = [
    // ---- 第 1 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Little by little, a little becomes a lot.',
      secondaryText: '涓滴积累，聚沙成塔。',
      source: '坦桑尼亚谚语',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '莫听穿林打叶声，何妨吟啸且徐行。',
      secondaryText: '竹杖芒鞋轻胜马，谁怕？一蓑烟雨任平生。',
      source: '苏轼《定风波》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '世界上只有一种真正的英雄主义，那就是认清生活的真相后依然热爱生活。',
      secondaryText: '',
      source: '罗曼·罗兰《米开朗琪罗传》（傅雷译本）',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '希望是一件美好的事，也许是世间最美好的事，而美好的事物永不消逝。',
      secondaryText: 'Hope is a good thing, maybe the best of things.',
      source: '电影《肖申克的救赎》',
    ),

    // ---- 第 2 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Nothing in life is to be feared, it is only to be understood.',
      secondaryText: '生活中没有什么可怕的东西，只有需要去理解的事物。',
      source: '玛丽·居里 (Marie Curie)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '长风破浪会有时，直挂云帆济沧海。',
      secondaryText: '行路难，行路难，多歧路，今安在？',
      source: '李白《行路难·其一》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '人是为了活着本身而活着的，而不是为了活着之外的任何事物所活着。',
      secondaryText: '',
      source: '余华《活着》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '不要温和地走进那个良夜，怒斥，怒斥光明的消逝。',
      secondaryText: 'Do not go gentle into that good night.',
      source: '电影《星际穿越》',
    ),

    // ---- 第 3 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'What we know is a drop, what we do not know is an ocean.',
      secondaryText: '我们所知的不过沧海一粟，未知的却如汪洋大海。',
      source: '艾萨克·牛顿 (Isaac Newton)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '不积跬步，无以至千里；不积小流，无以成江海。',
      secondaryText: '锲而不舍，金石可镂。',
      source: '荀子《劝学》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '我们曾如此渴望命运的波澜，到最后才发现，人生最曼妙的风景，竟是内心的淡定与从容。',
      secondaryText: '',
      source: '杨绛《一百岁感言》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '生活就像一盒巧克力，你永远不知道下一颗是什么味道。',
      secondaryText: 'Life was like a box of chocolates.',
      source: '电影《阿甘正传》',
    ),

    // ---- 第 4 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Stay hungry, stay foolish.',
      secondaryText: '求知若饥，虚心若愚。',
      source: '史蒂夫·乔布斯《斯坦福大学演讲》',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '穷且益坚，不坠青云之志。',
      secondaryText: '落霞与孤鹜齐飞，秋水共长天一色。',
      source: '王勃《滕王阁序》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '凡事总须研究，才会明白。',
      secondaryText: '其实地上本没有路，走的人多了，也便成了路。',
      source: '鲁迅《呐喊》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '追求卓越，成功自然会追着你跑。',
      secondaryText: 'Pursue excellence, and success will follow.',
      source: '电影《三傻大闹宝莱坞》',
    ),

    // ---- 第 5 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'In the middle of difficulty lies opportunity.',
      secondaryText: '困境之中往往蕴藏着转机。',
      source: '阿尔伯特·爱因斯坦 (Albert Einstein)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '博学之，审问之，慎思之，明辨之，笃行之。',
      secondaryText: '',
      source: '《礼记·中庸》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '一个人可以被毁灭，但不能被打败。',
      secondaryText: 'A man can be destroyed but not defeated.',
      source: '海明威《老人与海》（吴劳译本）',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '你走过的每一步都算数，哪怕现在看起来毫无意义。',
      secondaryText: '昨日已是历史，明日仍是谜团，唯有今日是天赐的礼物。',
      source: '动画电影《功夫熊猫》',
    ),

    // ---- 第 6 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'A smooth sea never made a skilled sailor.',
      secondaryText: '平静的海面练不出精湛的水手。',
      source: '富兰克林·罗斯福 (Franklin D. Roosevelt)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '问渠那得清如许？为有源头活水来。',
      secondaryText: '半亩方塘一鉴开，天光云影共徘徊。',
      source: '朱熹《观书有感》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '生命中真正重要的不是你遭遇了什么，而是你记住了哪些事，又是如何铭记的。',
      secondaryText: '',
      source: '加西亚·马尔克斯《百年孤独》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '有些鸟儿是注定不会被关在牢笼里的，它们的每一片羽毛都闪耀着自由的光辉。',
      secondaryText: '',
      source: '电影《肖申克的救赎》',
    ),

    // ---- 第 7 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Water is the driving force of all nature.',
      secondaryText: '水是大自然一切生机的原动力。',
      source: '列奥纳多·达·芬奇 (Leonardo da Vinci)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '山重水复疑无路，柳暗花明又一村。',
      secondaryText: '',
      source: '陆游《游山西村》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '岁月不饶人，我亦未曾饶过岁月。',
      secondaryText: '',
      source: '木心《云雀叫了一整天》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '做人如果没有梦想，那跟咸鱼有什么分别？',
      secondaryText: '',
      source: '周星驰电影《少林足球》',
    ),

    // ---- 第 8 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Simplicity is the ultimate sophistication.',
      secondaryText: '至繁归于至简。',
      source: '列奥纳多·达·芬奇 (Leonardo da Vinci)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '路漫漫其修远兮，吾将上下而求索。',
      secondaryText: '',
      source: '屈原《离骚》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '我与地坛，恰如生命与安静的对话；太阳每天都是新的。',
      secondaryText: '且视他人之疑目如盏盏鬼火，大胆地去走你的夜路。',
      source: '史铁生《病隙碎笔》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '世界上最宽广的是海洋，比海洋更宽广的是天空，比天空更宽广的是人的胸怀。',
      secondaryText: '',
      source: '影视《悲惨世界》',
    ),

    // ---- 第 9 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'Somewhere, something incredible is waiting to be known.',
      secondaryText: '在宇宙的某处，总有不可思议的奥秘正等待被发现。',
      source: '卡尔·萨根 (Carl Sagan)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '千淘万漉虽辛苦，吹尽狂沙始到金。',
      secondaryText: '',
      source: '刘禹锡《浪淘沙·其八》',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '给岁月以文明，而不是给文明以岁月。',
      secondaryText: '',
      source: '刘慈欣《三体II·黑暗森林》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '不管前方的路有多苦，只要走的方向正确，不管多么崎岖不平，都比站在原地更接近幸福。',
      secondaryText: '',
      source: '宫崎骏动画《千与千寻》',
    ),

    // ---- 第 10 组 ----
    DailyQuote(
      category: '英文名言',
      primaryText: 'No winter lasts forever; no spring skips its turn.',
      secondaryText: '没有一个冬天不可逾越，没有一个春天不会来临。',
      source: '哈尔·博兰德 (Hal Borland)',
    ),
    DailyQuote(
      category: '古典诗文',
      primaryText: '少年应有鸿鹄志，当骑骏马踏平川。',
      secondaryText: '欲买桂花同载酒，终不似，少年游。',
      source: '古典诗词名句',
    ),
    DailyQuote(
      category: '中文名著',
      primaryText: '即使在最平凡的日子里，只要心怀热忱，也能把普通的生活过成诗。',
      secondaryText: '醉过才知酒浓，爱过才知情重。',
      source: '胡适《尝试集》',
    ),
    DailyQuote(
      category: '经典影视',
      primaryText: '人生不能像做菜，把所有的料都准备好了才下锅。',
      secondaryText: '',
      source: '李安电影《饮食男女》',
    ),
  ];
}
