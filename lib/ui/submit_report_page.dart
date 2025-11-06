// lib/ui/submit_report_page.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../models/report.dart';
import '../services/encryption_service.dart';
import '../services/ipfs_service.dart';
import '../services/blockchain_service.dart';

class SubmitReportPage extends StatefulWidget {
  const SubmitReportPage({Key? key}) : super(key: key);

  @override
  State<SubmitReportPage> createState() => _SubmitReportPageState();
}

class _SubmitReportPageState extends State<SubmitReportPage> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _pickedFilePath;
  bool _loading = false;

  // Replace with real recipient public keys & IDs (authorities/counsellors).
  final Map<String, String> recipients = {
    // recipientId : recipientPublicKeyBase64 (X25519 raw public key bytes base64)
    'authority1': 'TODO_BASE64_X25519_PUBKEY',
  };

  // Configure these for blockchain
  final String privateKeyHex = 'TODO_PRIVATE_KEY_HEX';
  final String contractAddressHex = 'TODO_CONTRACT_ADDRESS';

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles();
    if (res != null && res.files.isNotEmpty) {
      setState(() {
        _pickedFilePath = res.files.first.path;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _loading = true);

    try {
      final report = Report(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        attachmentPath: _pickedFilePath,
        anonymous: true,
      );

      // 1) Build payload bytes (json)
      final payloadJson = jsonEncode(report.toJson());
      final payloadBytes = Uint8List.fromList(utf8.encode(payloadJson));

      // 2) Generate AES key and encrypt payload
      final encSvc = EncryptionService();
      final aesKey = await encSvc.generateAesKey();
      final encrypted = await encSvc.encryptPayload(payloadBytes, aesKey);
      final ciphertextBase64 = encrypted['ciphertextBase64']!;
      final nonceBase64 = encrypted['nonceBase64']!;
      final tagBase64 = encrypted['tagBase64']!;

      // 3) Wrap AES key for each recipient
      final wrappedKeys = <Map<String, dynamic>>[];
      for (final entry in recipients.entries) {
        final recipientId = entry.key;
        final recipientPub = entry.value;
        final wrapped = await encSvc.wrapAesKeyForRecipient(
          aesKey: aesKey,
          recipientId: recipientId,
          recipientPublicKeyBase64: recipientPub,
        );
        wrappedKeys.add(wrapped.toJson());
      }

      // 4) Construct an envelope JSON and upload to IPFS
      final envelope = {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'payload': ciphertextBase64,
        'nonce': nonceBase64,
        'tag': tagBase64,
        'wrappedKeys': wrappedKeys,
        'meta': {
          'formatVersion': 1,
          'anonymous': report.anonymous,
        }
      };

      final envelopeBytes = utf8.encode(jsonEncode(envelope));

      final cid = await IpfsService.uploadBytes(
        bytes: envelopeBytes,
        fileName: 'report_${DateTime.now().millisecondsSinceEpoch}.json',
      );

      // 5) submit to blockchain
      final bc = await BlockchainService.create(
        privateKeyHex: privateKeyHex,
        contractAddressHex: contractAddressHex,
      );

      final txHash = await bc.submitReport(
        cid: cid,
        jurisdictionId: 1,
        tags: 'abuse',
      );

      // done
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Submitted. CID: $cid\nTx: $txHash')),
      );
    } catch (e, st) {
      debugPrint('Submit error: $e\n$st');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Submission failed: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text('HerSafeSpace — Submit Report')),
        body: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            children: [
              TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Brief title')),
              const SizedBox(height: 8),
              TextField(
                controller: _descCtrl,
                decoration: const InputDecoration(labelText: 'Describe what happened'),
                minLines: 3,
                maxLines: 6,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Attach file'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_pickedFilePath ?? 'No file')),
                ],
              ),
              const SizedBox(height: 20),
              _loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _submit,
                      child: const Text('Encrypt → IPFS → Submit on-chain'),
                    ),
            ],
          ),
        ));
  }
}
