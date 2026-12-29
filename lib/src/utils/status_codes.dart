/// Every HTTP status code in one class, e.g. `4` returns 400 to 499.
List<int> statusCodesInClass(int statusClass) {
  return List<int>.generate(100, (i) => statusClass * 100 + i, growable: false);
}
