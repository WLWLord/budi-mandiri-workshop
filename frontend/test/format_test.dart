import 'package:flutter_test/flutter_test.dart';
import 'package:bm_workshop/api.dart';
void main(){
 test('format IDR dan tanggal',(){
  expect(rupiah(2230000),'Rp 2.230.000');
  expect(dateLabel('2026-12-24'),'24/12/2026');
  expect(intVal('35'),35);
 });
}
