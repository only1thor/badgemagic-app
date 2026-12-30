import 'dart:convert';
import 'dart:io';

import 'package:badgemagic/models/badge_draft.dart';
import 'package:badgemagic/models/clipart.dart';
import 'package:badgemagic/others/converters.dart';
import 'package:badgemagic/others/file_helper.dart';
import 'package:badgemagic/others/localization_service.dart';
import 'package:badgemagic/providers/animation_badge_provider.dart';
import 'package:badgemagic/providers/editor_session.dart';
import 'package:badgemagic/providers/inline_image_provider.dart';
import 'package:badgemagic/providers/service_locator.dart';
import 'package:badgemagic/providers/speed_dial_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory documents;
  late InlineImageProvider images;
  late AnimationBadgeProvider preview;
  late EditorSession session;

  EditorSession createSession() {
    preview = AnimationBadgeProvider();
    return EditorSession(
      images: images,
      preview: preview,
      speedProvider: SpeedDialProvider(preview),
    );
  }

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('editor_session_test');
    PathProviderPlatform.instance = FakePathProvider(documents.path);
    SharedPreferences.setMockInitialValues({});
    setupLocator();
    await GetIt.instance<LocalizationService>().init(const Locale('en'));
    images = GetIt.instance<InlineImageProvider>();
    await images.generateImageCache();
    session = createSession();
  });

  tearDown(() async {
    session.dispose();
    preview.stopAnimation();
    await GetIt.instance.reset();
    documents.deleteSync(recursive: true);
  });

  Map<String, dynamic> readBadge(String name) =>
      jsonDecode(File('${documents.path}/$name.json').readAsStringSync());

  Future<String?> save(String text) {
    session.text.text = text;
    return session.save(fallbackName: 'Badge');
  }

  test('New badges are named after their message, without duplicates',
      () async {
    expect(await save('Hello'), 'Hello');
    expect(session.hasUnsavedChanges, isFalse);
    await session.newBadge();
    expect(session.text.text, isEmpty);
    expect(await save('hello'), 'hello 2');
    expect(images.savedBadgeCache.map((badge) => badge.key),
        ['hello 2.json', 'Hello.json']);
  });

  test('Saving again changes the same badge', () async {
    await save('Hello');
    session.setSpeed(8);
    session.toggleEffect(1);
    expect(session.hasUnsavedChanges, isTrue);
    expect(await save('Bye'), 'Hello');

    final message = readBadge('Hello')['messages'][0];
    expect(message['text'], await Converters().messageTohex('Bye', false));
    expect(message['speed'], '0x70');
    expect(message['flash'], isTrue);
    expect(images.savedBadgeCache, hasLength(1));
  });

  test('Unsaved edits are kept while another badge is open', () async {
    await save('One');
    await session.newBadge();
    await save('Two');
    await session.openBadge('One.json');
    session.text.text = 'One, changed';
    session.setSpeed(5);

    await session.openBadge('Two.json');
    expect(session.text.text, 'Two');
    expect(session.draft.speed, 1);
    expect(session.hasUnsavedChanges, isFalse);

    await session.openBadge('One.json');
    expect(session.text.text, 'One, changed');
    expect(session.draft.speed, 5);
    expect(session.hasUnsavedChanges, isTrue);
  });

  test('Clearing a new badge can be undone', () async {
    session.text.text = 'Draft';
    final cleared = await session.newBadge();
    expect(session.text.text, isEmpty);
    await session.restoreNewBadge(cleared!);
    expect(session.text.text, 'Draft');
    session.text.text = '';
    expect(await session.newBadge(), isNull);
  });

  test('An animation replaces the message only for as long as it is selected',
      () async {
    session.text.text = 'Hello';
    session.selectMotion(2);
    session.toggleEffect(0);
    const message = BadgeDraft(text: 'Hello', mode: 2, effects: {0});
    expect(session.draft, message);

    session.showAnimations();
    expect(session.draft, message);
    await session.selectAnimation(mode: 9);
    expect(session.draft, const BadgeDraft(mode: 9));
    await session.selectAnimation(gif: 'assets/gifs/smiley.gif');
    expect(session.draft.isAnimation, isTrue);
    expect(preview.isGifActive, isTrue);

    await session.showMessage();
    expect(session.draft, message);
    expect(preview.isGifActive, isFalse);
    expect(session.showsAnimations, isFalse);
  });

  test('Adding a clipart returns to the message', () async {
    session.text.text = 'Hi';
    session.showAnimations();
    await session.selectAnimation(mode: 9);
    await session.addClipart(3);
    expect(session.text.text, contains('Hi'));
    expect(session.text.text, contains('<<'));
    expect(session.showsAnimations, isFalse);
  });

  test('Deleting a part of a clipart placeholder deletes all of it', () {
    session.text.value = const TextEditingValue(
        text: 'a<<12>>b', selection: TextSelection.collapsed(offset: 7));
    session.text.value = const TextEditingValue(
        text: 'a<<12>b', selection: TextSelection.collapsed(offset: 6));
    expect(session.text.text, 'ab');
    expect(session.text.selection.baseOffset, 1);
  });

  test('Splitting keeps its screens while another motion is selected', () {
    session.selectMotion(5);
    session.text.value = const TextEditingValue(
        text: 'One|Two', selection: TextSelection.collapsed(offset: 7));
    session.selectMotion(0);
    expect(session.text.text, 'Two');
    session.selectMotion(5);
    expect(session.text.text, 'One|Two');
  });

  test('An imported badge without its text keeps its pixels', () async {
    const pixels = ['00386CC6C6FEC6C6C6C600'];
    File('${documents.path}/Import.json').writeAsStringSync(jsonEncode({
      'messages': [
        {'text': pixels, 'speed': '0x20', 'mode': '0x04'}
      ],
    }));
    expect(await session.openBadge('Import.json'), isTrue);
    expect(session.isImported, isTrue);
    expect(session.hasUnsavedChanges, isFalse);
    expect(session.draft, const BadgeDraft(speed: 3, mode: 4));
    expect(preview.getNewGrid().expand((row) => row), contains(true));

    session.setSpeed(6);
    expect(await session.save(fallbackName: 'Badge'), 'Import');
    expect(readBadge('Import')['messages'][0]['text'], pixels);
    expect(readBadge('Import')['messages'][0]['speed'], '0x50');

    session.text.text = 'New';
    expect(session.isImported, isFalse);
  });

  test('Renaming and deleting the open badge elsewhere is followed', () async {
    await save('One');
    await FileHelper().renameBadge('One.json', 'Uno');
    session.renamed('One.json', 'Uno.json');
    expect(session.name, 'Uno');

    final deleted = await FileHelper().deleteWithUndo('Uno.json');
    await session.deleted('Uno.json');
    expect(session.filename, isNull);
    expect(session.text.text, isEmpty);
    expect(images.savedBadgeCache, isEmpty);

    await FileHelper().restore(deleted!);
    await session.openBadge('Uno.json');
    expect(session.text.text, 'One');
  });

  test('A copy gets its own name and keeps the text', () async {
    await save('One');
    expect(await FileHelper().duplicateBadge('One.json'), 'One 2.json');
    await session.openBadge('One 2.json');
    expect(session.text.text, 'One');
  });

  test('The unsaved badge is there after a restart', () async {
    session.text.text = 'Draft';
    session.setSpeed(4);
    session.selectMotion(3);
    session.toggleEffect(2);
    await Future<void>.delayed(const Duration(milliseconds: 700));

    session.dispose();
    preview.stopAnimation();
    session = createSession();
    await session.restore();
    expect(session.draft,
        const BadgeDraft(text: 'Draft', speed: 4, mode: 3, effects: {2}));
  });

  test('A clipart keeps its number and padding after a restart', () async {
    final clipart = Clipart(pixels: [
      [1, 1]
    ], padding: 0);
    final files = FileHelper();
    final first = await files.saveClipart(clipart, 'first');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final second = await files.saveClipart(clipart, 'second');
    final numbers = [
      for (final name in [first, second]) (images.clipartKey(name)! as List)[1]
    ];
    expect(numbers.toSet(), hasLength(2));

    images.imageCache.clear();
    images.clipartsCache.clear();
    await images.generateImageCache();
    images.isCacheInitialized = false;
    await images.generateImageCache();
    expect([
      for (final name in [first, second]) (images.clipartKey(name)! as List)[1]
    ], numbers);
    expect(images.clipartsCache[first]!.width, 2);
  });
}
