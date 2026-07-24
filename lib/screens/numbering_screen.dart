import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../services/numbering_service.dart';

class NumberingScreen extends StatefulWidget {
  const NumberingScreen({super.key});

  @override
  State<NumberingScreen> createState() => _NumberingScreenState();
}

class _NumberingScreenState extends State<NumberingScreen> with SingleTickerProviderStateMixin {
  String? _originalFilePath;
  String? _outputFilePath;
  bool _isProcessing = false;
  
  String _selectedFormat = 'simple'; 
  String _selectedPosition = 'bottom_right';

  late TabController _tabController;
  final NumberingService _service = NumberingService();

  // Liste des formats disponibles
  final List<Map<String, dynamic>> _formats = [
    {'value': 'simple', 'label': 'Classique (1)', 'icon': Icons.looks_one},
    {'value': 'prefix', 'label': 'Préfixe (Page 1)', 'icon': Icons.format_list_numbered},
    {'value': 'fraction', 'label': 'Fraction (1/5)', 'icon': Icons.pie_chart_outline},
    {'value': 'red_hex', 'label': 'Hexagone Rouge', 'icon': Icons.hexagon_outlined},
    {'value': 'gold_ribbon', 'label': 'Cadre Ruban', 'icon': Icons.card_giftcard},
    {'value': 'gold_plaque', 'label': 'Plaque Or', 'icon': Icons.label_important_outline},
    {'value': 'gold_seal', 'label': 'Sceau Or', 'icon': Icons.verified_outlined},
    {'value': 'heart_pink', 'label': 'Cœur Rose', 'icon': Icons.favorite_border},
    {'value': 'shield_emerald', 'label': 'Bouclier Vert', 'icon': Icons.shield_outlined},
    {'value': 'diamond_sapphire', 'label': 'Saphir Bleu', 'icon': Icons.diamond_outlined},
    {'value': 'star_gold', 'label': 'Étoile Or', 'icon': Icons.star_border},
    {'value': 'minimal_chic', 'label': 'Pilule Noire', 'icon': Icons.panorama_wide_angle},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null && result.files.single.path != null) {
      if (!mounted) return;
      setState(() {
        _originalFilePath = result.files.single.path;
        _outputFilePath = null;
        _tabController.index = 0;
      });
    }
  }

  Future<void> _processNumbering() async {
    if (_originalFilePath == null) return;
    setState(() => _isProcessing = true);
    
    final path = await _service.addPageNumbers(
      inputPath: _originalFilePath!,
      format: _selectedFormat,
      position: _selectedPosition,
    );
    
    if (!mounted) return;
    
    setState(() {
      _isProcessing = false;
      _outputFilePath = path;
    });

    if (path != null) {
      _tabController.index = 1;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('PDF numéroté avec succès !', style: TextStyle(color: Colors.white)), 
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Une erreur est survenue.', style: TextStyle(color: Colors.white)), 
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('Design & Numérotation', style: TextStyle(fontWeight: FontWeight.w600, color: colorScheme.onSurface)),
        centerTitle: true,
        backgroundColor: colorScheme.surface,
        elevation: 0,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: theme.dividerColor, height: 1),
        ),
      ),
      body: Row(
        children: [
          _buildSettingsPanel(),
          Expanded(child: _buildPreviewArea()),
        ],
      ),
    );
  }

  Widget _buildSettingsPanel() {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Container(
      width: 360,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(right: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _buildFileSelector(),
                const SizedBox(height: 32),
                Text("Style Visuel", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: colorScheme.onSurface)),
                const SizedBox(height: 16),
                _buildFormatDropdown(),
                const SizedBox(height: 32),
                Text("Position", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: colorScheme.onSurface)),
                const SizedBox(height: 16),
                _buildVisualPositionSelector(),
              ],
            ),
          ),
          
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              border: Border(top: BorderSide(color: theme.dividerColor)),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _isProcessing || _originalFilePath == null ? null : _processNumbering,
                    icon: _isProcessing 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.auto_awesome),
                    label: Text(_isProcessing ? 'Génération...' : 'Appliquer le design'),
                  ),
                ),
                if (_outputFilePath != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: () {
                         ScaffoldMessenger.of(context).showSnackBar(
                           const SnackBar(content: Text('Enregistrement du fichier déclenché...')),
                         );
                      },
                      icon: const Icon(Icons.save_alt),
                      label: const Text('Enregistrer le fichier'),
                    ),
                  ),
                ]
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileSelector() {
    bool hasFile = _originalFilePath != null;
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: _pickFile,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: hasFile 
              ? (isDark ? Colors.green.withValues(alpha: 0.15) : Colors.green.shade50) 
              : colorScheme.primaryContainer.withValues(alpha: isDark ? 0.1 : 0.2),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: hasFile 
                  ? (isDark ? Colors.green.shade400 : Colors.green) 
                  : colorScheme.primary.withValues(alpha: 0.5)
          ),
        ),
        child: Column(
          children: [
            Icon(
              hasFile ? Icons.check_circle : Icons.upload_file, 
              size: 40, 
              color: hasFile ? (isDark ? Colors.green.shade400 : Colors.green) : colorScheme.primary
            ),
            const SizedBox(height: 12),
            Text(
              hasFile ? "Document chargé" : "Sélectionner un PDF",
              style: TextStyle(color: colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatDropdown() {
    final theme = Theme.of(context);
    
    return DropdownButtonFormField<String>(
      initialValue: _selectedFormat,
      dropdownColor: theme.colorScheme.surface,
      style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 16),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: theme.dividerColor)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: theme.dividerColor)),
        filled: true,
        fillColor: theme.colorScheme.surface,
      ),
      // CORRECTION ICI : Spécification de <String> et transtypage manuel des attributs `as String` et `as IconData`
      items: _formats.map((f) => DropdownMenuItem<String>(
        value: f['value'] as String,
        child: Row(
          children: [
            Icon(f['icon'] as IconData, size: 20, color: theme.colorScheme.onSurfaceVariant), 
            const SizedBox(width: 12), 
            Text(f['label'] as String)
          ],
        ),
      )).toList(),
      onChanged: (val) => setState(() => _selectedFormat = val!),
    );
  }

  Widget _buildVisualPositionSelector() {
    final theme = Theme.of(context);
    
    return Center(
      child: Container(
        width: 140,
        height: 180,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface, 
          border: Border.all(color: theme.dividerColor), 
          borderRadius: BorderRadius.circular(8)
        ),
        child: Stack(
          children: [
            Positioned(top: 8, right: 8, child: _positionDot('top_right')),
            Positioned(top: 8, left: 0, right: 0, child: Center(child: _positionDot('top_center'))),
            Positioned(bottom: 8, right: 8, child: _positionDot('bottom_right')),
            Positioned(bottom: 8, left: 0, right: 0, child: Center(child: _positionDot('bottom_center'))),
            Positioned(bottom: 8, left: 8, child: _positionDot('bottom_left')),
          ],
        ),
      ),
    );
  }

  Widget _positionDot(String pos) {
    bool isSelected = _selectedPosition == pos;
    final theme = Theme.of(context);
    
    return GestureDetector(
      onTap: () => setState(() => _selectedPosition = pos),
      child: Container(
        width: 24, height: 24,
        decoration: BoxDecoration(
          color: isSelected ? theme.colorScheme.primary : theme.disabledColor.withValues(alpha: 0.2), 
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? theme.colorScheme.primary : theme.dividerColor, 
            width: 2
          )
        ),
      ),
    );
  }

  Widget _buildPreviewArea() {
    final theme = Theme.of(context);
    
    return Column(
      children: [
        Container(
          color: theme.colorScheme.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.unselectedWidgetColor,
            dividerColor: theme.dividerColor,
            tabs: const [Tab(text: "Original"), Tab(text: "Résultat")],
          ),
        ),
        Expanded(child: TabBarView(
          controller: _tabController,
          children: [
            _buildPdfView(_originalFilePath, "Aucun PDF sélectionné"),
            _buildPdfView(_outputFilePath, "PDF non généré"),
          ],
        )),
      ],
    );
  }

  Widget _buildPdfView(String? path, String placeholder) {
    final theme = Theme.of(context);
    
    if (path == null) {
      return Container(
        color: theme.scaffoldBackgroundColor,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.picture_as_pdf, size: 64, color: theme.disabledColor.withValues(alpha: 0.3)),
              const SizedBox(height: 16),
              Text(placeholder, style: TextStyle(color: theme.hintColor, fontSize: 16)),
            ],
          )
        ),
      );
    }
    return Container(
      color: theme.scaffoldBackgroundColor,
      child: SfPdfViewer.file(File(path))
    );
  }
}
