import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ChatBubble extends StatefulWidget {
  final String message;
  final bool isUser;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isUser,
  });

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> with SingleTickerProviderStateMixin {
  
  bool copied = false;
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void copyMessage() {
    Clipboard.setData(
      ClipboardData(
        text: widget.message,
      ),
    );

    setState(() {
      copied = true;
    });

    Future.delayed(
      const Duration(seconds: 2),
      () {
        if (mounted) {
          setState(() {
            copied = false;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Récupération dynamique du thème de l'application
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return FadeTransition(
      opacity: _animation,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: widget.isUser 
              ? MainAxisAlignment.end 
              : MainAxisAlignment.start,
          children: [
            
            if (!widget.isUser) _aiAvatar(colorScheme),
            
            if (!widget.isUser) const SizedBox(width: 10),

            Flexible(
              child: Column(
                crossAxisAlignment: widget.isUser 
                    ? CrossAxisAlignment.end 
                    : CrossAxisAlignment.start,
                children: [
                  
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      // Utilisation des couleurs sémantiques (primary pour l'utilisateur, secondaryContainer pour l'IA)
                      color: widget.isUser 
                          ? colorScheme.primary 
                          : colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(22),
                        topRight: const Radius.circular(22),
                        bottomLeft: Radius.circular(widget.isUser ? 22 : 5),
                        bottomRight: Radius.circular(widget.isUser ? 5 : 22),
                      ),
                      boxShadow: [
                        BoxShadow(
                          // Ombre adaptative au thème
                          color: theme.shadowColor.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: SelectableText(
                      widget.message,
                      toolbarOptions: const ToolbarOptions(
                        copy: true,
                        selectAll: true,
                      ),
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        height: 1.5,
                        // Couleur du texte contrastante selon le fond
                        color: widget.isUser 
                            ? colorScheme.onPrimary 
                            : colorScheme.onSecondaryContainer,
                      ) ?? TextStyle( // Fallback si le textTheme est null
                        fontSize: 15,
                        height: 1.5,
                        color: widget.isUser 
                            ? colorScheme.onPrimary 
                            : colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),

                  if (!widget.isUser) const SizedBox(height: 6),
                  if (!widget.isUser) _copyButton(theme, colorScheme),
                ],
              ),
            ),

            if (widget.isUser) const SizedBox(width: 10),
            
            if (widget.isUser) _userAvatar(colorScheme),
            
          ],
        ),
      ),
    );
  }

  Widget _aiAvatar(ColorScheme colorScheme) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Dégradé utilisant les couleurs primaires et tertiaires du thème
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.tertiary, 
          ],
        ),
      ),
      child: Icon(
        Icons.smart_toy,
        color: colorScheme.onPrimary, 
      ),
    );
  }

  Widget _userAvatar(ColorScheme colorScheme) {
    return CircleAvatar(
      radius: 21,
      // Fond adaptatif
      backgroundColor: colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.person,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _copyButton(ThemeData theme, ColorScheme colorScheme) {
    return InkWell(
      onTap: copyMessage,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              copied ? Icons.check : Icons.copy,
              size: 15,
              // Le vert est un indicateur universel de succès, sinon on prend la couleur du thème
              color: copied ? Colors.green : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Text(
              copied ? "Copié" : "Copier",
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: copied ? Colors.green : colorScheme.onSurfaceVariant,
              ) ?? TextStyle( // Fallback
                fontSize: 12,
                color: copied ? Colors.green : colorScheme.onSurfaceVariant,
              ),
            )
          ],
        ),
      ),
    );
  }
}