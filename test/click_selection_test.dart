import 'dart:io';

import 'package:click/providers/clicks_provider.dart';
import 'package:click/screens/clicks_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class Gallery extends ChangeNotifier implements ClicksProvider {
  @override
  final clicks = [File('first.jpg'), File('second.jpg')];
  @override
  bool get isLoading => false;
  final exported = <String>[];
  @override
  Future<void> exportShot(File photo) async {
    if (photo.path == 'second.jpg') throw StateError('save failed');
    exported.add(photo.path);
  }

  @override
  Future<Set<String>> deleteSelected(List<File> photos) async {
    clicks.removeWhere(photos.contains);
    notifyListeners();
    return {};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('selection, partial export, cancel and confirm deletion', (
    t,
  ) async {
    final gallery = Gallery();
    await t.pumpWidget(
      ChangeNotifierProvider<ClicksProvider>.value(
        value: gallery,
        child: const MaterialApp(home: ClicksScreen()),
      ),
    );
    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    await tap('Select');
    await tap('Select all');
    await tap('Deselect all');
    expect(find.text('Select photos'), findsOneWidget);
    await tap('Select all');
    await tap('Save to Photos');
    expect(gallery.exported, ['first.jpg']);
    expect(find.text('1 selected'), findsOneWidget);
    await tap('Delete');
    await tap('Cancel');
    expect(gallery.clicks.length, 2);
    expect(find.text('1 selected'), findsOneWidget);
    await tap('Delete');
    await tap('Delete');
    expect(gallery.clicks.single.path, 'first.jpg');
    expect(find.text('Your clicks'), findsOneWidget);
  });
}
