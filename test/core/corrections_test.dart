import 'dart:convert';
import 'dart:io';

import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:edelsten/core/text_filter.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';

void main() {
  setUp(useMemoryStore);

  SampleCorrectionRepository repository([String? json]) =>
      SampleCorrectionRepository(bundle: FakeBundle(json ?? sampleCorrections));

  Future<Correction> propose(
    SampleCorrectionRepository corrections, {
    StoneField field = StoneField.hardness,
  }) => corrections.propose(
    stoneId: 'ruby',
    field: field,
    value: '9 environ',
    source: 'https://fr.wikipedia.org/wiki/Rubis',
    author: 'Essai',
  );

  group('communauté d\'exemple', () {
    test('la mienne se retrouve, puis se supprime', () async {
      final mine = await propose(repository());
      final reopened = repository();
      final found = (await reopened.getCorrections('ruby')).first;
      expect((found.mine, found.id, found.value), (true, mine.id, '9 environ'));
      expect(found.field, StoneField.hardness);
      expect(await reopened.getCorrections('quartz'), isEmpty);

      await expectLater(propose(reopened), throwsStateError);
      await propose(reopened, field: StoneField.colors);
      await reopened.delete(found);
      expect(
        (await repository().getCorrections('ruby'))
            .where((correction) => correction.mine)
            .single
            .field,
        StoneField.colors,
      );
    });

    test('une approbation par personne, qu\'on peut retirer', () async {
      final corrections = repository();
      Future<Correction> almost(SampleCorrectionRepository from) async =>
          (await from.getCorrections('ruby'))
              .firstWhere((correction) => correction.author == 'Presque');
      final before = await almost(corrections);
      expect((before.approvals, before.adopted), (2, false));
      await corrections.setApproval(before, approved: true);
      await corrections.setApproval(before, approved: true);
      final after = await almost(repository());
      expect((after.approvals, after.approved, after.adopted), (3, true, true));
      await corrections.setApproval(after, approved: false);
      expect((await almost(repository())).approvals, 2);
    });

    test('signalée, je ne la vois plus', () async {
      final corrections = repository();
      await corrections.report(
        (await corrections.getCorrections('ruby')).first,
      );
      expect(await repository().getCorrections('ruby'), hasLength(1));
    });

    test('les miennes et mes approbations, sur toutes les pierres', () async {
      final corrections = repository();
      expect(await corrections.getMine(), isEmpty);
      final [almost, approved] = await corrections.getCorrections('ruby');
      final mine = await propose(corrections);
      await corrections.setApproval(almost, approved: true);
      await corrections.setApproval(approved, approved: true);
      await corrections.report(approved);

      final reopened = repository();
      final found = {
        for (final correction in await reopened.getMine())
          correction.id: correction,
      };
      expect(found.keys, unorderedEquals([mine.id, almost.id, approved.id]));
      expect(found[mine.id]!.mine, isTrue);
      expect((found[almost.id]!.approvals, found[almost.id]!.gone), (3, false));
      // Signalée : son texte ne se montre plus, mon approbation se retire.
      final gone = found[approved.id]!;
      expect((gone.gone, gone.approved, gone.value), (true, true, ''));
      await reopened.setApproval(gone, approved: false);
      await reopened.setApproval(found[almost.id]!, approved: false);
      await reopened.delete(found[mine.id]!);
      expect(await repository().getMine(), isEmpty);
    });

    test('ni approuver ni signaler la mienne', () async {
      final corrections = repository();
      final mine = await propose(corrections);
      await expectLater(
        corrections.setApproval(mine, approved: true),
        throwsStateError,
      );
      await expectLater(corrections.report(mine), throwsStateError);
    });

    test('un fichier illisible est relu la fois suivante', () async {
      final bundle = FakeBundle(null);
      final corrections = SampleCorrectionRepository(bundle: bundle);
      await expectLater(corrections.getCorrections('ruby'), throwsStateError);
      bundle.json = sampleCorrections;
      expect(await corrections.getCorrections('ruby'), hasLength(2));
    });
  });

  group('modèle', () {
    late FlakyCorrections corrections;
    late CorrectionsModel model;
    late Stone ruby;

    setUp(() async {
      corrections = FlakyCorrections(repository());
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        correctionRepository: corrections,
      );
      ruby = (await locator<StoneRepository>().getOneStone('ruby'))!;
      model = CorrectionsModel();
    });
    tearDown(() => locator.reset());

    test('ne lit qu\'une fois, celles à approuver d\'abord', () async {
      await model.open(ruby);
      await model.open(ruby);
      expect(corrections.reads, 1);
      expect(model.corrections.map((correction) => correction.author), [
        'Presque',
        'Approuvée',
      ]);
      expect(model.adoptedFor(StoneField.countries)?.author, 'Approuvée');
      expect(model.adoptedFor(StoneField.hardness), isNull);
      await model.toggleApproval(model.corrections.first);
      expect(model.adoptedFor(StoneField.hardness)?.value, '8,9');
    });

    test('une correction reprise par la fiche ne s\'y répète pas', () async {
      final fixed = Stone(
        id: 'ruby',
        title: 'Rubis',
        countries: const ['Birmanie', 'Mozambique', 'Kenya'],
      );
      await model.open(fixed);
      expect(model.adoptedFor(StoneField.countries), isNull);
    });

    test('un échec remet l\'écran dans l\'état d\'avant', () async {
      await model.open(ruby);
      corrections.working = false;
      final before = model.corrections;
      expect(await model.toggleApproval(before.first), isFalse);
      expect(await model.report(before.first), isFalse);
      expect(model.corrections.first.approvals, 2);
      expect(model.corrections, hasLength(2));
    });
  });

  test('les données corrigeables sont celles qui ont une source', () {
    expect([
      for (final field in StoneField.facts) field.name,
    ], unorderedEquals(Stone.sourcedFields));
  });

  group('source', () {
    final examples = jsonDecode(
      File('firebase/sources.examples.json').readAsStringSync(),
    ) as Map<String, dynamic>;

    test('sites acceptés et refusés, comme dans les règles', () {
      for (final url in examples['accepted'] as List) {
        expect(SourceUrl.parse(url as String), url);
      }
      for (final url in examples['refused'] as List) {
        expect(SourceUrl.parse(url as String), isNull, reason: url);
      }
    });

    test('une adresse collée est remise en forme', () {
      for (final typed in [
        ' https://fr.wikipedia.org/wiki/Améthyste ',
        'fr.wikipedia.org/wiki/Améthyste',
        'HTTPS://FR.Wikipedia.org/wiki/Améthyste',
      ]) {
        expect(
          SourceUrl.parse(typed),
          'https://fr.wikipedia.org/wiki/Am%C3%A9thyste',
        );
      }
      expect(SourceUrl.parse('fr.wikipedia.org/${'a' * 300}'), isNull);
      expect(SourceUrl.parse('https://['), isNull);
    });
  });

  test('l\'exemple livré respecte les règles d\'une correction', () async {
    final stones = {
      for (final stone in jsonDecode(
        File('assets/data/stones.json').readAsStringSync(),
      ) as List)
        (stone as Map<String, dynamic>)['id']: Stone.fromMap(stone),
    };
    final json = File(SampleCorrectionRepository.samplePath).readAsStringSync();
    final sample = [
      for (final id in stones.keys)
        ...await repository(json).getCorrections(id as String),
    ];
    expect(sample, hasLength((jsonDecode(json) as List).length));
    expect({for (final correction in sample) correction.id}, hasLength(6));
    expect(sample.where((correction) => correction.isPicture), hasLength(2));
    for (final correction in sample) {
      expect(TextProblem.of(correction.value), isNull);
      expect(TextProblem.of(correction.author), isNull);
      if (correction.isPicture) {
        expect(
          CommonsFile.parse(correction.source)?.url,
          correction.source,
          reason: correction.id,
        );
        expect(CommonsFile.licenseOf(correction.license), isNotNull);
        expect([
          for (final picture in stones[correction.stoneId]!.pictures)
            CommonsFile.parse(picture.url),
        ], isNot(contains(CommonsFile.parse(correction.source))));
        continue;
      }
      expect(SourceUrl.parse(correction.source), correction.source);
      expect(correction.source, contains('oldid='));
      expect(
        correction.value,
        isNot(correction.field.of(stones[correction.stoneId]!)),
      );
    }
  });
}
