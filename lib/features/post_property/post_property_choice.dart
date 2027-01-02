/// `PP20261115-4587`. The four digits are the supplied suffix, not a guess.
String partnerApplicationId(DateTime when, int suffix) {
  final year = when.year.toString().padLeft(4, '0');
  final month = when.month.toString().padLeft(2, '0');
  final day = when.day.toString().padLeft(2, '0');
  final tail = (suffix.abs() % 10000).toString().padLeft(4, '0');
  return 'PP$year$month$day-$tail';
}
