import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

void main() {
  test('every missing answer belongs to the step that asks it', () {
    for (final intent in ['room', 'shared_space', 'whole', 'pg']) {
      final gaps = wizardGaps(ListingDraft(listingIntent: intent));
      for (final gap in gaps) {
        final step = wizardStepForGap(gap);
        final basic =
            gap.contains('what you want to list') || gap.contains('title');
        expect(
          step == 0 && !basic,
          isFalse,
          reason: '"$gap" ($intent) has no step, so Basic Info would ask it',
        );
      }
    }
  });

  test('private or shared is asked on the house rules step', () {
    expect(
      wizardStepForGap('Say whether the bedroom is private or shared.'),
      wizardStepForGap('Say whether pets are allowed.'),
    );
  });
}
