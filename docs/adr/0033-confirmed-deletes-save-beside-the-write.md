# Confirmed deletes save beside the write

Removing an InspectionItem joins InspectionItemIntake. The remove takes the InspectionItem and no form. Removing an Inspection stays on the inspection lifecycle module. It takes the Inspection, saves through `saveContext()`, and does not fill a missing id, date, or Stamp. Abandon stays the instance method that deletes and does not save (ADR-0006). The model cascades an Inspection delete to its InspectionItems. Remaining items keep their sequence numbers. Customer deletion stays a separate undo.

Both inspection gestures call that one remove after their own confirm. Each screen owns its confirm and its failure sentence. The screen removes that record from the list, and updates the header count and the empty state, only when the save holds. A false result rolls back only the view context `saveContext()` saves, and only when that delete is still pending. A delete in any other context stays deleted, so a private-store test can see the record gone.

**Considered options:** Put both saving deletes on Intake. Build `InspectionFormViewModel(existingInspection:)` just to delete. Leave the two Inspection gestures calling `deleteObject` themselves. Add a save port so a test can force a rollback. Roll back whatever context the record lives in. Confirmed deletes save beside the write that stored the row (chosen).

**Consequences:** Do not teach the screen `deleteObject`. Do not run the editing init on a delete. Do not save from abandon. Do not renumber items after a removal. Do not add a save port. Do not drop the row when the save returns false. Intake tests see the item gone and the sibling sequence numbers unchanged. Lifecycle tests see the Inspection gone, items included. Abandon tests stay, and they still expect no save.
