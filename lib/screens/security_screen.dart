import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/security_service.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  String? _selectedFilePath;
  final TextEditingController _passController = TextEditingController();
  bool _allowPrinting = false;
  bool _isProcessing = false;
  final SecurityService _securityService = SecurityService();

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (result != null && mounted) setState(() => _selectedFilePath = result.files.single.path);
  }

  Future<void> _secure() async {
    if (_selectedFilePath == null || _passController.text.isEmpty) return;
    setState(() => _isProcessing = true);
    
    final path = await _securityService.protectPdf(
      _selectedFilePath!, 
      userPassword: _passController.text,
      allowPrinting: _allowPrinting,
    );
    
    if (!mounted) return;
    setState(() => _isProcessing = false);
    
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(path != null ? 'PDF sécurisé : $path' : 'Erreur'),
      backgroundColor: path != null ? Colors.green : Colors.red,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Protéger PDF')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                title: Text(_selectedFilePath ?? 'Sélectionner un PDF'),
                trailing: IconButton(onPressed: _pickFile, icon: const Icon(Icons.picture_as_pdf)),
              ),
            ),
            TextField(controller: _passController, decoration: const InputDecoration(labelText: 'Mot de passe'), obscureText: true),
            SwitchListTile(title: const Text('Autoriser l\'impression'), value: _allowPrinting, onChanged: (v) => setState(() => _allowPrinting = v)),
            const SizedBox(height: 20),
            FilledButton(onPressed: _isProcessing ? null : _secure, child: const Text('Appliquer protection')),
          ],
        ),
      ),
    );
  }
}
