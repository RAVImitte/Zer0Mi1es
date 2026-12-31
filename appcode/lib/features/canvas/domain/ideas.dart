/// Something to draw today. Both phones show the same one.
const _ideas = [
  'You two on the moon',
  'Your first date, as you remember it',
  'What’s outside your window',
  'Your partner as an animal',
  'The house you’ll live in one day',
  'One of you draws a head, the other the body',
  'Your favourite meal together',
  'A pet you don’t have yet',
  'Today’s weather, both of them',
  'A map of your next trip',
  'Each other with your eyes closed',
  'What you’d do with one free day together',
  'A monster that likes hugs',
  'Your mood as a colour',
  'Finish whatever the other one starts',
  'A silly hat for your partner',
  'The two of you at eighty',
  'A cake for no reason',
  'Your song, without words',
  'A sea with something hiding in it',
  'Matching tattoos you’d never get',
  'The bridge between your two cities',
  'What you dreamed about',
  'Your partner’s superpower',
  'A garden, one flower each',
  'The train that takes you there',
  'Something that made you laugh',
  'Your sofa, with both of you on it',
];

/// [day] is the shared day, "2026-10-14".
String ideaFor(String day) {
  final days = DateTime.parse('${day}T00:00:00Z').millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  return _ideas[days % _ideas.length];
}
