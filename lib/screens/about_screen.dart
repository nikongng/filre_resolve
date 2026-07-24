import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('À propos')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Image.asset(
              'assets/icons/app_icon.png',
              width: 84,
              height: 84,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'File Resolve',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Des outils simples pour travailler avec vos PDF.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Version 1.0.0',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 28),
          _sectionTitle(context, 'Ce que vous pouvez faire'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildBadge(context, 'Fusionner', Icons.merge_type),
              _buildBadge(context, 'Convertir', Icons.transform),
              _buildBadge(context, 'OCR', Icons.text_snippet),
              _buildBadge(context, 'Compresser', Icons.compress),
              _buildBadge(context, 'Protéger', Icons.lock_outline),
              _buildBadge(context, 'Modifier', Icons.edit_outlined),
            ],
          ),
          const SizedBox(height: 28),
          _sectionTitle(context, 'Développeur'),
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: colors.primaryContainer,
                        backgroundImage: const AssetImage('assets/icons/dev.jpeg'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'PUNGA Nicolas',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  _buildContactRow(context, Icons.email_outlined, 'ngwamashi495@gmail.com', 'mailto:ngwamashi495@gmail.com'),
                  _buildContactRow(context, Icons.phone_outlined, '+243 97 959 33 84', 'tel:+243 97 959 33 84'),
                  _buildContactRow(context, Icons.link, 'LinkedIn', 'https://www.linkedin.com/in/ir-ng-6068651a2'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Merci d’utiliser File Resolve.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _buildBadge(BuildContext context, String label, IconData icon) {
    final colors = Theme.of(context).colorScheme;
    return Chip(
      avatar: Icon(icon, size: 18, color: colors.primary),
      label: Text(label),
      side: BorderSide.none,
      backgroundColor: colors.primaryContainer.withValues(alpha: 0.35),
    );
  }

  Widget _buildContactRow(BuildContext context, IconData icon, String label, String url) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: colors.primary),
      title: Text(label),
      onTap: () => _launchUrl(context, url),
    );
  }

  Future<void> _launchUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir ce lien.')),
      );
    }
  }
}
