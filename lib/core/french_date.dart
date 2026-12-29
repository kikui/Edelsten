/// « 05/02/2026 ».
String frenchDate(DateTime date) {
  String two(int number) => '$number'.padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}
