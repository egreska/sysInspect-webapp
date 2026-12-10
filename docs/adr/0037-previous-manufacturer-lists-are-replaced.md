# Previous manufacturer lists are replaced

Site Racking kept one manufacturer list for Upright Frames, Beams, Cross Bars, Anchors, and Row Spacers, and a second list for Wire Decks. Both lists held built-in names and names an inspector had added. The lists are now the current ones: Upright Frames and Beams share a list, and Wire Decks, Cross Bars, Anchors, and Row Spacers each have their own. Reading a list deletes entries still stored under the previous kind strings. A manufacturer already stored on a customer row stays stored. Safety Clips stay a present flag and a count, with no manufacturer list.

The old shared list did not record which section an added name belonged to. Keeping those names on Upright Frames and Beams would leave an anchor brand there. Copying them onto every new list would put rack brands on Anchors. Changing the text stored on a customer would alter a recorded site.

**Considered options:** Keep added names on the Upright Frames and Beams list. Copy added names onto every list that used the old shared catalog. Rewrite stored customer manufacturer text to the new names. Delete the previous entries and leave stored customer text (chosen).

**Consequences:** Do not merge rows whose kind is `manufacturer` or `wireDeckManufacturer` into the new lists. Do not remove a manufacturer string from a customer. A name added after the replacement stays on its list. Upright Frames and Beams are one list, so a name added on either section shows on both. A later read must not treat that name as a previous entry. The wire-deck kind string is `wireDeckManufacturers`, so retiring `wireDeckManufacturer` does not delete it. Deck types are outside this replacement.
