import 'dart:convert';
import 'package:http/http.dart' as http;
typedef Json = Map<String, dynamic>;
class ApiException implements Exception {
  final String message; final int status;
  ApiException(this.message, this.status);
  @override String toString() => message;
}
class ApiClient {
  Uri url(String resource, [Map<String, String> query = const {}]) {
    final origin = const String.fromEnvironment('API_ORIGIN');
    final root = origin.isEmpty ? Uri.base : Uri.parse(origin);
    return root.resolve('/api/$resource').replace(queryParameters: query.isEmpty ? null : query);
  }
  Future<dynamic> get(String resource, [Map<String, String> query = const {}]) async =>
    _read(await http.get(url(resource, query)).timeout(const Duration(seconds: 25)));
  Future<dynamic> post(String resource, Json body) async =>
    _read(await http.post(url(resource), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)).timeout(const Duration(seconds: 25)));
  dynamic _read(http.Response response) {
    dynamic data;
    try {data = jsonDecode(utf8.decode(response.bodyBytes));} catch (_) {
      throw ApiException('Respons server tidak valid ('+response.statusCode.toString()+').', response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(data is Map ? (data['error'] ?? 'Permintaan gagal').toString() : 'Permintaan gagal', response.statusCode);
    }
    return data;
  }
}
final api = ApiClient();
Json jsonMap(dynamic v) => Map<String,dynamic>.from(v as Map);
List<Json> rows(dynamic v) => (v as List).map(jsonMap).toList();
int intVal(dynamic v) => v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? 0;
String txt(dynamic v,[String fallback='—']) => (v == null || v.toString().isEmpty) ? fallback : v.toString();
String rupiah(dynamic value) {
  final n = intVal(value); final s = n.abs().toString();
  final out = StringBuffer();
  for (var i=0;i<s.length;i++) {if(i>0 && (s.length-i)%3==0) out.write('.');out.write(s[i]);}
  return (n<0?'-':'')+'Rp '+out.toString();
}
String dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
DateTime jakartaNow() => DateTime.now().toUtc().add(const Duration(hours:7));
String dateLabel(dynamic v) {
  final d=DateTime.tryParse(v?.toString()??'');
  if(d==null)return '—';final local=d.isUtc?d.add(const Duration(hours:7)):d;
  return '${local.day.toString().padLeft(2,'0')}/${local.month.toString().padLeft(2,'0')}/${local.year}';
}
