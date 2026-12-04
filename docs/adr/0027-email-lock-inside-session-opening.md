# The Email lock sits inside Session opening

Session opening is the only writer of this phone's Email lock. `login`, `reset`, `confirmDeletion`, and `recovery` return the notice. The count, the 15-minute refusal, and the quiet 30 minutes stay behind that. A locked email is refused before a miss is recorded or a count is cleared. A correct login, or a reset that has written the new password, clears the count only while the email is not locked. A Delete Account password does not change the count. The remaining-tries sentence stays on the login refusal and the Security Answer refusal.

**Considered options:** leave the count public and let login, reset, and password recovery each write it; delete the count type and fold the timer into Session opening; keep the count as implementation and let only Session opening write it (chosen).

**Consequences:** Do not record or clear the Email lock from a screen or from password recovery. Do not clear a locked email. Do not assert the count from a test. Assert the locked notice, the refusal, and that a Delete Account password leaves the next login uncounted. Time tests advance the clock behind Session opening. The remaining-tries sentence is notice text, not a counter the caller reads.
