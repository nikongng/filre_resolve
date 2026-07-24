import 'package:flutter/material.dart';

import '../models/page_difference.dart';
import '../models/pdf_difference.dart';

class DifferencePanel extends StatelessWidget {
  final List<PageDifference> differences;
  final int differenceCount;
  final int currentDifference;
  final PdfDifference? selectedDifference;

  final ValueChanged<int> onOpenDifference;
  final ValueChanged<PdfDifference> onSelectDifference;

  const DifferencePanel({
    super.key,
    required this.differences,
    required this.differenceCount,
    required this.currentDifference,
    required this.selectedDifference,
    required this.onOpenDifference,
    required this.onSelectDifference,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      child: Card(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Différences",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text("$differenceCount"),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: differences.length,
                itemBuilder: (context, index) {
                  final page = differences[index];

                  return ExpansionTile(
                    title: Text("Page ${page.page}"),
                    initiallyExpanded:
                        index == currentDifference,
                    onExpansionChanged: (open) {
                      if (open) {
                        onOpenDifference(index);
                      }
                    },
                    children: page.differences.map((difference) {
                      final added =
                          difference.type ==
                              DifferenceType.added;

                      return Material(
                        color: Theme.of(context).colorScheme.surface,
                        child: ListTile(
                        selected:
                            selectedDifference ==
                                difference,
                        leading: Icon(
                          added
                              ? Icons.add_circle
                              : Icons.remove_circle,
                          color: added
                              ? Colors.green
                              : Colors.red,
                        ),
                        title: Text(difference.text),
                        onTap: () {
                          onSelectDifference(difference);
                        },
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
