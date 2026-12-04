# A missing Stamp is not visible

This phone shows a Customer, Inspection, or InspectionItem only when its Stamp is this Session. A Report can be built only from those Inspections. The web drops a record with no Stamp and does not learn the Session id. A record that has a Stamp stays on the web. One Inspector has one Session, so the phone and the web show the same rows until a second Session exists.

**Considered options:** Leave the web as the whole private database. Teach the web the Session id and match it. Drop a missing Stamp on the web, and match this Session on the phone (chosen).

**Consequences:** The Report list is the phone query that still loads every Inspection. The web load entity does not read the Stamp today, so it has to start reading that field and then drop an empty one. An InspectionItem with no Stamp stays hidden even when its Inspection has one. That is already the phone's item list. Do not show those items as a fallback. ADR 0015 still holds: inspections follow the Apple ID, and a second Session is not offered. This does not reopen the Claim write in ADR 0018.
