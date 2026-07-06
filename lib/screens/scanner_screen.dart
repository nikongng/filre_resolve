import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:crop_your_image/crop_your_image.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _cropController = CropController();

  File? _imageFile;
  Uint8List? _croppedData;

  Future<void> _takePhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera);

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _croppedData = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner un document')),

      body: _imageFile == null
          ? Center(
              child: FilledButton.icon(
                onPressed: _takePhoto,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Prendre une photo'),
              ),
            )
          : _croppedData == null
              ? Column(
                  children: [
                    Expanded(
                      child: Crop(
                        image: _imageFile!.readAsBytesSync(),
                        controller: _cropController,
                        withCircleUi: false,
                        onCropped: (result) {
                          if (result is CropSuccess) {
                            setState(() {
                              _croppedData = result.croppedImage;
                            });
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Erreur lors du recadrage.'),
                              ),
                            );
                          }
                        },
                      ),
                    ),

                    const SizedBox(height: 10),

                    FilledButton(
                      onPressed: () => _cropController.crop(),
                      child: const Text('Recadrer et valider'),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Expanded(
                      child: Image.memory(
                        _croppedData!,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _imageFile = null;
                          _croppedData = null;
                        });
                      },
                      child: const Text('Reprendre'),
                    ),
                  ],
                ),
    );
  }
}