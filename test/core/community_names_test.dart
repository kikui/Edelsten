import 'dart:convert';

import 'package:edelsten/core/community_names.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/note_search.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';

const _quartz = Stone(id: 'quartz', title: 'Quartz');
const _ruby = Stone(id: 'ruby', title: 'Rubis', otherNames: ['Corindon rouge']);
const _catalog = [_quartz, _ruby];

Correction _name(
  String value, {
  String stoneId = 'quartz',
  int approvals = 3,
  bool hidden = false,
}) => Correction(
  id: '$stoneId/$value/$approvals',
  stoneId: stoneId,
  field: StoneField.otherNames,
  value: value,
  source: 'https://fr.wikipedia.org/wiki/Exemple',
  author: 'Essai',
  date: DateTime(2026),
  approvals: approvals,
  hidden: hidden,
);

List<String> _values(List<Correction> names) => [
  for (final name in names) name.value,
];

void main() {
  test('seuls les noms approuvés servent, chacun une fois', () {
    final names = usableNames(_catalog, [
      _name('Cristal de roche'),
      _name('cristal-de-roche', approvals: 5),
      _name('Pas assez', approvals: 2),
      _name('Masqué', hidden: true),
      // Le nom d'une pierre du catalogue, ou un de ses autres noms.
      _name('rubis'),
      _name('Corindon Rouge'),
      _name('Cristal de roche', stoneId: 'ruby'),
    ]);
    expect(_values(names), ['cristal-de-roche', 'Cristal de roche']);
    expect([for (final name in names) name.stoneId], ['quartz', 'ruby']);
  });

  test('la recherche trouve une pierre par le nom de la communauté', () {
    final stones = addNames(_catalog, [_name('Cristal de roche')]);
    expect(stones.last, same(_ruby));
    final [quartz, _] = stones;
    expect(quartz.otherNames, isEmpty);
    expect(quartz.communityNames, ['Cristal de roche']);
    for (final typed in ['cristal', 'Cristal de roche', 'cristal de rcohe']) {
      expect(searchByName(stones, typed).stones, [quartz], reason: typed);
      expect(otherNameFound(quartz, typed), 'Cristal de roche');
    }
    expect(suggestByName(stones, 'cri'), [quartz]);

    final note = Note(id: '1', text: 'Belle', stoneId: 'quartz', updated: _day);
    final found = searchNotes([note], 'roche', stones: stones).notes.single;
    expect(found.otherName, 'Cristal de roche');

    // Un nom retiré ne se cherche plus.
    final without = addNames(stones, const []);
    expect(searchByName(without, 'cristal').stones, isEmpty);
  });

  test('communauté d\'exemple : le nom se trouve une fois approuvé', () async {
    useMemoryStore();
    Map<String, Object> name(String value, int approvals) => {
      'stone': 'quartz',
      'field': 'otherNames',
      'value': value,
      'source': 'https://fr.wikipedia.org/wiki/Quartz',
      'author': value,
      'date': '2026-01-01',
      'approvals': approvals,
    };
    final bundle = FakeBundle(
      jsonEncode([name('Approuvé', 3), name('Presque', 2)]),
    );
    final corrections = SampleCorrectionRepository(bundle: bundle);
    Future<List<String>> adopted() async =>
        _values(await corrections.getAdoptedNames());
    expect(await adopted(), ['Approuvé']);
    // La mienne n'a pas encore d'approbation.
    await corrections.propose(
      stoneId: 'quartz',
      field: StoneField.otherNames,
      value: 'Le mien',
      source: 'https://fr.wikipedia.org/wiki/Quartz',
      author: 'Essai',
    );
    final [approved, almost] = (await corrections.getCorrections('quartz'))
        .where((correction) => !correction.mine)
        .toList();
    await corrections.setApproval(almost, approved: true);
    expect(await adopted(), ['Approuvé', 'Presque']);
    await corrections.report(approved);
    expect(await adopted(), ['Presque']);
  });
}

final _day = DateTime(2026);
