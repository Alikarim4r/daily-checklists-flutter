import 'package:checklist_shared/src/models/enums.dart';
import 'package:checklist_shared/src/models/inspection.dart';
import 'package:flutter_test/flutter_test.dart';

/// Locks the approved answer colours: the ideal answer is blue, the opposite
/// answer is red, N/A is black, and unchosen columns stay empty. The screen
/// (`checklist_form_layout.dart`) and the PDF (`inspection_report_exporter.dart`)
/// both map these codes to the same blue and red.
void main() {
  InspectionItem item(String ideal, ChecklistResponse? answer) =>
      InspectionItem(
        itemIndex: 1,
        description: 'Floor is clean',
        defaultAnswer: ideal,
        response: answer,
      );

  test('ideal Yes: Yes is blue, No is red, N/A is black', () {
    expect(
      item('Y', ChecklistResponse.yes).checkColorFor(ChecklistResponse.yes),
      ColorCode.ok,
    );
    expect(
      item('Y', ChecklistResponse.no).checkColorFor(ChecklistResponse.no),
      ColorCode.problem,
    );
    expect(
      item('Y', ChecklistResponse.na).checkColorFor(ChecklistResponse.na),
      ColorCode.na,
    );
  });

  test('ideal No flips the colours: No is blue, Yes is red', () {
    expect(
      item('N', ChecklistResponse.no).checkColorFor(ChecklistResponse.no),
      ColorCode.ok,
    );
    expect(
      item('N', ChecklistResponse.yes).checkColorFor(ChecklistResponse.yes),
      ColorCode.problem,
    );
    expect(
      item('n', ChecklistResponse.no).checkColorFor(ChecklistResponse.no),
      ColorCode.ok,
    );
  });

  test('columns that were not chosen stay empty', () {
    final answered = item('Y', ChecklistResponse.yes);
    expect(answered.checkColorFor(ChecklistResponse.no), ColorCode.empty);
    expect(answered.checkColorFor(ChecklistResponse.na), ColorCode.empty);
    final blank = item('Y', null);
    for (final column in ChecklistResponse.values) {
      expect(blank.checkColorFor(column), ColorCode.empty);
    }
  });
}
