import 'dart:io';
import 'package:crypto/crypto.dart';

/// Copy an explicitly selected local model. Never write to the original file.
/// Commit the staged copy only after both size and digest match.
Future<void> restoreBacyModel(Stream<List<int>> source, File destination, {
  required int expectedBytes, required String expectedSha256,
  void Function(double)? onProgress,
}) async {
  final work=await destination.parent.createTemp('.restore-model-');
  try {
    final staged=File('${work.path}/model.part');
    final output=await staged.open(mode:FileMode.write);
    var total=0;
    var reported=-1;
    try {
      await for(final chunk in source){
        total+=chunk.length;
        if(total>expectedBytes)throw const FormatException('Model is too large');
        await output.writeFrom(chunk);
        final percent=100*total~/expectedBytes;
        if(percent!=reported){
          reported=percent;
          onProgress?.call(percent/100);
        }
      }
      await output.flush();
    } finally {
      await output.close();
    }
    if(total!=expectedBytes||(await sha256.bind(staged.openRead()).first).toString()!=expectedSha256){
      throw const FormatException('Model does not match expected bytes');
    }
    await staged.rename(destination.path);
  } finally {
    await work.delete(recursive:true);
  }
}
