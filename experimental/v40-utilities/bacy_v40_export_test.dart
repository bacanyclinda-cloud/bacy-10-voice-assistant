import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_assistant/support/bacy_exports.dart';

String part(Archive archive,String name) =>
    utf8.decode(archive.findFile(name)!.content as List<int>);

void main(){
  test('Word preserves multiline Unicode content and escapes XML',(){
    final a=ZipDecoder().decodeBytes(BacyExports.docx('A & B','First line\nVana va mina <ok>'));
    final xml=part(a,'word/document.xml');
    expect(xml,contains('A &amp; B'));
    expect(xml,contains('Vana va mina &lt;ok&gt;'));
    expect(part(a,'_rels/.rels'),contains('word/document.xml'));
  });
  test('Excel exports separate cells and never executes user text',(){
    final a=ZipDecoder().decodeBytes(BacyExports.xlsx('Fruit\tPrice\nMango\t=1+1'));
    final xml=part(a,'xl/worksheets/sheet1.xml');
    expect(xml,contains('r="B2" t="inlineStr"'));
    expect(xml,contains('=1+1'));
    expect(xml,isNot(contains('<f>')));
    expect(()=>BacyExports.xlsx(List.filled(51,'x').join('\t')),throwsFormatException);
  });
}
