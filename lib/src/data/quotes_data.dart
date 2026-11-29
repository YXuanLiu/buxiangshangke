class DailyQuote {
  final String english;
  final String chinese;
  final String author;

  const DailyQuote({
    required this.english,
    required this.chinese,
    required this.author,
  });
}

/// 每日英语名言库（按一年中的日期确定性轮换，离线稳定可用，并支持点击手动换一句或在线更新）
class QuotesRepository {
  static DailyQuote quoteForDate(DateTime date, {int offset = 0}) {
    final startOfYear = DateTime(date.year, 1, 1);
    final dayOfYear = date.difference(startOfYear).inDays;
    final idx = (dayOfYear + date.year * 7 + offset).abs() % builtInQuotes.length;
    return builtInQuotes[idx];
  }

  static const List<DailyQuote> builtInQuotes = [
    DailyQuote(
      english: 'Little by little, a little becomes a lot.',
      chinese: '涓滴积累，聚沙成塔。',
      author: 'Tanzanian Proverb',
    ),
    DailyQuote(
      english: 'Nothing in life is to be feared, it is only to be understood.',
      chinese: '生活中没有什么可怕的东西，只有需要去理解的事物。',
      author: 'Marie Curie',
    ),
    DailyQuote(
      english: 'Stay hungry, stay foolish.',
      chinese: '求知若饥，虚心若愚。',
      author: 'Steve Jobs',
    ),
    DailyQuote(
      english: 'The secret of getting ahead is getting started.',
      chinese: '取得领先的秘诀就是现在开始行动。',
      author: 'Mark Twain',
    ),
    DailyQuote(
      english: 'Water is the driving force of all nature.',
      chinese: '水是大自然一切生机的原动力。',
      author: 'Leonardo da Vinci',
    ),
    DailyQuote(
      english: 'What we know is a drop, what we do not know is an ocean.',
      chinese: '我们所知的不过沧海一粟，未知的却如汪洋大海。',
      author: 'Isaac Newton',
    ),
    DailyQuote(
      english: 'Well begun is half done.',
      chinese: '好的开始是成功的一半。',
      author: 'Aristotle',
    ),
    DailyQuote(
      english: 'Simplicity is the ultimate sophistication.',
      chinese: '至繁归于至简。',
      author: 'Leonardo da Vinci',
    ),
    DailyQuote(
      english: 'It always seems impossible until it is done.',
      chinese: '在事情完成之前，它总看起来像是不可能的。',
      author: 'Nelson Mandela',
    ),
    DailyQuote(
      english: 'In the middle of difficulty lies opportunity.',
      chinese: '困境之中往往蕴藏着转机。',
      author: 'Albert Einstein',
    ),
    DailyQuote(
      english: 'He who has a why to live can bear almost any how.',
      chinese: '心怀目标之人，足以从容面对沿途的一切风雨。',
      author: 'Friedrich Nietzsche',
    ),
    DailyQuote(
      english: 'Do what you can, with what you have, where you are.',
      chinese: '立足当下，善用手中所持，尽己所能。',
      author: 'Theodore Roosevelt',
    ),
    DailyQuote(
      english: 'Knowledge speaks, but wisdom listens.',
      chinese: '知识善于言辞，而智慧懂得倾听。',
      author: 'Jimi Hendrix',
    ),
    DailyQuote(
      english: 'A smooth sea never made a skilled sailor.',
      chinese: '平静的海面练不出精湛的水手。',
      author: 'Franklin D. Roosevelt',
    ),
    DailyQuote(
      english: 'The best way to predict the future is to create it.',
      chinese: '预测未来的最好方式，就是亲手去创造它。',
      author: 'Peter Drucker',
    ),
    DailyQuote(
      english: 'Action is the foundational key to all success.',
      chinese: '行动是一切成功的基石。',
      author: 'Pablo Picasso',
    ),
    DailyQuote(
      english: 'Every accomplishment starts with the decision to try.',
      chinese: '每一项成就都始于决定尝试的那一刻。',
      author: 'John F. Kennedy',
    ),
    DailyQuote(
      english: 'Patience and perseverance have a magical effect before which difficulties disappear.',
      chinese: '耐心与坚持有着神奇的力量，足以让困难消散。',
      author: 'John Quincy Adams',
    ),
    DailyQuote(
      english: 'Look deep into nature, and then you will understand everything better.',
      chinese: '深入观察自然，你会更好地理解万物。',
      author: 'Albert Einstein',
    ),
    DailyQuote(
      english: 'Success is the sum of small efforts, repeated day in and day out.',
      chinese: '成功是日复一日点滴努力的总和。',
      author: 'Robert Collier',
    ),
    DailyQuote(
      english: 'Somewhere, something incredible is waiting to be known.',
      chinese: '在某个地方，总有不可思议的奥秘正等待被发现。',
      author: 'Carl Sagan',
    ),
    DailyQuote(
      english: 'Rest when you are weary. Refresh and renew yourself.',
      chinese: '疲惫时不妨好好休息，让身心重新焕发活力。',
      author: 'Ralph Marston',
    ),
    DailyQuote(
      english: 'We are what we repeatedly do. Excellence, then, is not an act, but a habit.',
      chinese: '造就我们的是日复一日的坚持；卓越不是一时之举，而是一种习惯。',
      author: 'Will Durant',
    ),
    DailyQuote(
      english: 'Keep your face always toward the sunshine, and shadows will fall behind you.',
      chinese: '永远面向阳光，阴影自然会落在你身后。',
      author: 'Walt Whitman',
    ),
    DailyQuote(
      english: 'Science is magic that works.',
      chinese: '科学就是真正奏效的魔法。',
      author: 'Kurt Vonnegut',
    ),
    DailyQuote(
      english: 'An investment in knowledge pays the best interest.',
      chinese: '对知识的投资终将带来最丰厚的回报。',
      author: 'Benjamin Franklin',
    ),
    DailyQuote(
      english: 'Rivers know this: there is no hurry. We shall get there someday.',
      chinese: '河流深知这一点：不必匆忙，我们终有一天会抵达远方。',
      author: 'A. A. Milne',
    ),
    DailyQuote(
      english: 'Energy and persistence conquer all things.',
      chinese: '热忱与恒心足以征服一切。',
      author: 'Benjamin Franklin',
    ),
    DailyQuote(
      english: 'To live is to learn, and to learn is to grow.',
      chinese: '生活即是学习，学习即是成长。',
      author: 'Anonymous',
    ),
    DailyQuote(
      english: 'Turn your wounds into wisdom.',
      chinese: '把经历过的磨砺化作前行的智慧。',
      author: 'Oprah Winfrey',
    ),
    DailyQuote(
      english: 'One day or day one. You decide.',
      chinese: '是空想中的“某一天”，还是行动的“第一天”，由你决定。',
      author: 'Paulo Coelho',
    ),
    DailyQuote(
      english: 'Gentle persistence pierces even the hardest stone.',
      chinese: '滴水虽柔，恒久亦能穿石。',
      author: 'Ovid',
    ),
    DailyQuote(
      english: 'Dream big, start small, act now.',
      chinese: '怀抱远大理想，从微处着眼，自此刻启程。',
      author: 'Robin Sharma',
    ),
    DailyQuote(
      english: 'No winter lasts forever; no spring skips its turn.',
      chinese: '没有一个冬天不可逾越，没有一个春天不会来临。',
      author: 'Hal Borland',
    ),
    DailyQuote(
      english: 'Focus on progress, not perfection.',
      chinese: '专注于每天的进步，而不必苛求一蹴而就的完美。',
      author: 'Bill Phillips',
    ),
    DailyQuote(
      english: 'Your time is limited, so do not waste it living someone else’s life.',
      chinese: '你的时间有限，不要浪费在重复他人的生活上。',
      author: 'Steve Jobs',
    ),
  ];
}
