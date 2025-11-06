// lib/services/ipfs_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;

class IpfsService {
  // Replace with your Pinata JWT or API keys.
  // For Pinata you can use a JWT for simplicity.
  static const _pinataJwt = "TODO_REPLACE_WITH_PINATA_JWT";

  /// Upload bytes to IPFS as a file (multipart)
  /// Returns the CID string on success.
  static Future<String> uploadBytes({
    required List<int> bytes,
    required String fileName,
  }) async {
    final uri = Uri.parse('https://api.pinata.cloud/pinning/pinFileToIPFS');

    final request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $_pinataJwt';

    final multipart = http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: fileName,
      contentType: MediaType('application', 'octet-stream'),
    );

    request.files.add(multipart);

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return json['IpfsHash'] as String;
    } else {
      throw Exception('IPFS upload failed: ${response.statusCode} ${response.body}');
    }
  }
}

// Helper for content-type
class MediaType {
  final String type;
  final String subtype;
  MediaType(this.type, this.subtype);

  @override
  String toString() => '$type/$subtype';
}
