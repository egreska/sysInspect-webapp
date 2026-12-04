# The photo tally is a stored count

The item row's photo tally reads a stored count. It does not read the five photo binaries. The count is written wherever photos are replaced, and existing rows are filled in off the main thread. Until a row has been filled in, the tally is omitted. Opening the item still loads photo bytes off the main thread.

**Considered options:** Remove the tally. Compute it after the list appears. Store the count (chosen).

**Consequences:** The count is a new optional integer and a lightweight migration. A cell must not touch the photo binaries to answer how many. Filling in an old row may read those binaries once, off the main thread. The item form, the directory, and Reports stay UIKit.
