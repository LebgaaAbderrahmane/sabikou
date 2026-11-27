/// Motivational lines a group admin can attach to a habit reminder.
///
/// Qur'an only in the built-in set: the text is verifiable against a mushaf and
/// the reference travels with it. Hadith is deliberately absent — attribution
/// needs a verified collection, so those are typed in by the admin (the editor
/// accepts any text) rather than generated here.
class ReminderQuote {
  const ReminderQuote({
    required this.id,
    required this.text,
    required this.source,
  });

  final String id;
  final String text;
  final String source;
}

const List<ReminderQuote> reminderQuotes = <ReminderQuote>[
  ReminderQuote(
    id: 'dhikr',
    text: 'فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ',
    source: 'البقرة: 152',
  ),
  ReminderQuote(
    id: 'salah',
    text: 'وَأَقِمِ الصَّلَاةَ لِذِكْرِي',
    source: 'طه: 14',
  ),
  ReminderQuote(
    id: 'hasanat',
    text: 'إِنَّ الْحَسَنَاتِ يُذْهِبْنَ السَّيِّئَاتِ',
    source: 'هود: 114',
  ),
  ReminderQuote(
    id: 'sai',
    text: 'وَأَن لَّيْسَ لِلْإِنسَانِ إِلَّا مَا سَعَىٰ',
    source: 'النجم: 39',
  ),
  ReminderQuote(
    id: 'muhsinin',
    text: 'وَاللَّهُ يُحِبُّ الْمُحْسِنِينَ',
    source: 'آل عمران: 134',
  ),
  ReminderQuote(
    id: 'ibadah',
    text: 'وَمَا خَلَقْتُ الْجِنَّ وَالْإِنسَ إِلَّا لِيَعْبُدُونِ',
    source: 'الذاريات: 56',
  ),
];

ReminderQuote? quoteById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final quote in reminderQuotes) {
    if (quote.id == id) return quote;
  }
  return null;
}
