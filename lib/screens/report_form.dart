import 'package:flutter/material.dart';
import '../services/encryption_service.dart';
import '../services/ipfs_service.dart';
import '../services/blockchain_service.dart';

class ReportForm extends StatefulWidget {
  const ReportForm({super.key});

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  final _encryption = EncryptionService();
  final _ipfs = IPFSService();
  final _blockchain = BlockchainService();

  bool _loading = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final encrypted = _encryption.encryptText(_controller.text);
      final ipfsHash = await _ipfs.uploadToIPFS(encrypted);

      await _blockchain.init();
      final tx = await _blockchain.sendReport(ipfsHash);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report submitted! TX: $tx')),
      );
      _controller.clear();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report Abuse')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _controller,
                maxLines: 5,
                validator: (v) => v!.isEmpty ? 'Please describe the incident' : null,
                decoration: const InputDecoration(labelText: 'Describe the incident'),
              ),
              const SizedBox(height: 20),
              _loading
                  ? const CircularProgressIndicator()
                  : ElevatedButton(onPressed: _submit, child: const Text('Submit Report')),
            ],
          ),
        ),
      ),
    );
  }
}
