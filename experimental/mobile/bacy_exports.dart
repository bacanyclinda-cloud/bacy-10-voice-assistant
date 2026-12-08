import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class BacyExports {
  static String xml(String text)=>text.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'),'')
    .replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
    .replaceAll('"','&quot;').replaceAll("'",'&apos;');
  static String safeName(String text)=>text.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'),'_')
    .replaceAll(RegExp(r'^_+|_+$'),'');
  static Future<Uint8List> pdf(String title,String body)async{
    final doc=pw.Document(title:title);
    final chunks=<String>[];
    for(final line in body.split('\n')){
      final runes=line.runes.toList();
      if(runes.isEmpty){chunks.add('');continue;}
      for(int i=0;i<runes.length;i+=600){
        chunks.add(String.fromCharCodes(runes.skip(i).take(600)));
      }
    }
    doc.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,margin:const pw.EdgeInsets.all(42),
      maxPages:100,build:(_)=>[
        pw.Text(title,style:pw.TextStyle(fontSize:23,fontWeight:pw.FontWeight.bold)),
        pw.SizedBox(height:16),
        for(final line in chunks)pw.Padding(padding:const pw.EdgeInsets.only(bottom:5),
          child:pw.Text(line,style:const pw.TextStyle(fontSize:11,lineSpacing:2))),
      ]));
    return doc.save();
  }
  static Uint8List _zip(Map<String,String> entries){
    final archive=Archive();
    entries.forEach((path,content){final bytes=utf8.encode(content);archive.addFile(ArchiveFile(path,bytes.length,bytes));});
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
  static Uint8List docx(String title,String body){
    const ns='http://schemas.openxmlformats.org/wordprocessingml/2006/main';
    String p(String text,{bool bold=false})=>'<w:p><w:r>'
      +(bold?'<w:rPr><w:b/><w:sz w:val="36"/></w:rPr>':'')
      +'<w:t xml:space="preserve">'+xml(text)+'</w:t></w:r></w:p>';
    return _zip({
      '[Content_Types].xml':'<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
      '_rels/.rels':'<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>',
      'word/document.xml':'<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="'+ns+'"><w:body>'+p(title,bold:true)+body.split('\n').map((line)=>p(line)).join()+'<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr></w:body></w:document>',
    });
  }
  // TSV is explicit input. All spreadsheet cells are strings, never formulas.
  static Uint8List xlsx(String body){
    final rows=body.split('\n').take(1000).toList();
    String column(int index){var n=index+1;var name='';while(n>0){n--;name=String.fromCharCode(65+n%26)+name;n~/=26;}return name;}
    final sheet=StringBuffer('<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
    for(int r=0;r<rows.length;r++){
      sheet.write('<row r="'+(r+1).toString()+'">');
      final values=rows[r].split('\t').take(50).toList();
      for(int c=0;c<values.length;c++){
        sheet.write('<c r="'+column(c)+(r+1).toString()+'" t="inlineStr"><is><t xml:space="preserve">'+xml(values[c])+'</t></is></c>');
      }
      sheet.write('</row>');
    }
    sheet.write('</sheetData></worksheet>');
    return _zip({
      '[Content_Types].xml':'<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
      '_rels/.rels':'<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
      'xl/workbook.xml':'<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="BACY" sheetId="1" r:id="rId1"/></sheets></workbook>',
      'xl/_rels/workbook.xml.rels':'<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
      'xl/worksheets/sheet1.xml':sheet.toString(),
    });
  }
}
