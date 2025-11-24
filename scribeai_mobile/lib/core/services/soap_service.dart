import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../app_config.dart';
import '../network/scribe_http_client.dart';

class SOAPService {
  SOAPService({ScribeHttpClient? client})
      : _client = client ??
            ScribeHttpClient(
              baseUrl: AppConfig.apiBaseUrl,
            );

  final ScribeHttpClient _client;

  Future<String> generateSOAPNote(String sessionId) async {
    final response = await _client.postJson(
      '/api/sessions/$sessionId/soap',
      body: {},
    );

    if (response.statusCode >= 400) {
      throw Exception('Failed to generate SOAP note: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['soapNote'] as String;
  }

  Future<String> downloadSOAPNote({
    required String soapNote,
    required String sessionTitle,
  }) async {
    try {
      print('[SOAP] Starting download process...');
      
      // Use app-specific external storage (no permissions needed on Android 10+)
      Directory? directory;
      
      if (Platform.isAndroid) {
        // Get app-specific external storage directory
        directory = await getExternalStorageDirectory();
        if (directory != null) {
          // Create a Documents/SOAP_Notes subfolder
          final soapDir = Directory('${directory.path}/Documents/SOAP_Notes');
          if (!await soapDir.exists()) {
            print('[SOAP] Creating directory: ${soapDir.path}');
            await soapDir.create(recursive: true);
          }
          directory = soapDir;
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        throw Exception('Could not access storage directory');
      }

      print('[SOAP] Using directory: ${directory.path}');

      // Create filename with timestamp
      final now = DateTime.now();
      final timestamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      
      // Sanitize title
      String sanitizedTitle = sessionTitle
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .replaceAll(RegExp(r'\s+'), '_')
          .trim();
      
      if (sanitizedTitle.isEmpty) {
        sanitizedTitle = 'session';
      }
      
      if (sanitizedTitle.length > 30) {
        sanitizedTitle = sanitizedTitle.substring(0, 30);
      }
      
      final filename = 'SOAP_${sanitizedTitle}_$timestamp.txt';
      final filePath = '${directory.path}/$filename';

      print('[SOAP] Writing to file: $filePath');

      // Write file
      final file = File(filePath);
      await file.writeAsString(soapNote, flush: true);
      
      // Verify file was written
      if (!await file.exists()) {
        throw Exception('File was not created successfully');
      }
      
      final fileSize = await file.length();
      print('[SOAP] File saved successfully: $filePath (${fileSize} bytes)');

      return filePath;
    } catch (e, stackTrace) {
      print('[SOAP] Download error: $e');
      print('[SOAP] Stack trace: $stackTrace');
      throw Exception('Failed to save SOAP note: $e');
    }
  }

  Future<void> shareSOAPNote({
    required String soapNote,
    required String sessionTitle,
  }) async {
    try {
      print('[SOAP] Starting share process...');
      
      // Create a temporary file
      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      final timestamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      
      String sanitizedTitle = sessionTitle
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .replaceAll(RegExp(r'\s+'), '_')
          .trim();
      
      if (sanitizedTitle.isEmpty) {
        sanitizedTitle = 'session';
      }
      
      if (sanitizedTitle.length > 30) {
        sanitizedTitle = sanitizedTitle.substring(0, 30);
      }
      
      final filename = 'SOAP_${sanitizedTitle}_$timestamp.txt';
      final filePath = '${tempDir.path}/$filename';
      
      print('[SOAP] Creating temp file: $filePath');
      
      final file = File(filePath);
      await file.writeAsString(soapNote, flush: true);
      
      print('[SOAP] Sharing file...');
      
      // Share the file
      await Share.shareXFiles(
        [XFile(filePath)],
        subject: 'SOAP Note - $sessionTitle',
        text: 'SOAP Note for: $sessionTitle',
      );
      
      print('[SOAP] Share completed');
    } catch (e, stackTrace) {
      print('[SOAP] Share error: $e');
      print('[SOAP] Stack trace: $stackTrace');
      throw Exception('Failed to share SOAP note: $e');
    }
  }
}
