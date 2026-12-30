/// 1536 -> "1.5 KB". Finder 와 같은 1000 단위를 쓴다.
String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1000 && i < units.length - 1) {
    v /= 1000;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

/// 걸린 시간: `0:07`, `12:34`, 한 시간부터는 `1:02:03`.
String formatElapsed(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final seconds = two(d.inSeconds % 60);
  if (d.inHours == 0) return '${d.inMinutes}:$seconds';
  return '${d.inHours}:${two(d.inMinutes % 60)}:$seconds';
}
