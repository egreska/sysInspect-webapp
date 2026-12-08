# Systems Inspector

Field inspections of storage-rack systems: customers, inspections, and the issues recorded on each inspection item.

## Language

**InspectionItem**:
A single location on an Inspection (bay/position) where conditions are recorded. On an Inspection, items appear in the order they were recorded. Callers ask for photo bytes, not storage slots or file URLs. At most five photos. Those bytes are the JPEG from when the photo entered the form. A leftover file is copied unchanged. Callers ask for recorded Issues as Paths, not Flag maps or Core Data bools.
_Avoid_: line item, finding, row, location order, bay order, mapper photos, photoDataList, photoURL, packed photo tuples, issueFlagMap, applyIssueFlags

**InspectionItem reading**:
How an InspectionItem's location, bay, and Issue labels read on the list, the detail, and a Report. A missing, empty, or whitespace-only location or bay reads N/A. An empty Issue list reads No issues.
_Avoid_: No issues recorded, No issue selected

**Issue**:
A condition from a fixed hierarchy (parent, optional child, optional grandchild), recorded on an InspectionItem as a Path. Display labels come from those Paths; a leaf is listed only when its parent is recorded, and a Path label may contain the word damage as the condition itself.
_Avoid_: damage, finding, defect, DamageComponent, Flag map

**Report**:
An exported PDF or CSV of one or more Inspections. Callers pick from the Choices; ReportFromInspections turns that selection into Report. Report itself takes snapshots, not entities.
_Avoid_: export, package, document, ReportViewController hop, every Inspection in the store, unstamped Inspection

**Choices**:
The Inspections with this Session's Stamp that a caller may pick for a Report. No Narrowing means every stamped Inspection for that Session, and a missing Stamp is not a Choice. They are ordered newest first, or by customer name and then newest first. None matched is an empty result. A read that cannot finish leaves the previous Choices in place for the Narrowing that produced them.
_Avoid_: Report list, report rows, results

**Narrowing**:
The limits on Choices. At most one customer-name fragment, one date window, and one inspector-name fragment, and every limit applies. A fragment matches when that name contains it, ignoring case and accents. The customer fragment matches the Customer's name. The inspector fragment matches the name stored on the Inspection. A second limit of the same kind replaces the earlier one.
_Avoid_: filter, Filter, preset

**Date window**:
The date limit inside a Narrowing. Last 7 days and last 30 days run from that many days before now through now. A custom start and end, including a single day whose start and end are the same date, covers those calendar dates through the end of the last date.
_Avoid_: 7days, custom: string, bare ISO date

**Importance**:
How urgently an InspectionItem needs attention: Needs immediate attention, or Monitor. Critical means Needs immediate attention; a missing value, Repair, Urgent, or any other word means Monitor.
_Avoid_: Critical, Repair, Urgent, priority, severity

**InspectionItemIntake**:
The iOS module at the seam between InspectionItemFormState and InspectionItem: create, update, and hydrate. It also removes an InspectionItem that already exists. That remove does not take a form. If the save does not hold, the InspectionItem is still there.
_Avoid_: mapper, codec, DamageComponent factory, draft, InspectionItemDraft, deleteObject

**InspectionItemFormState**:
The in-memory form for one InspectionItem (location, Importance, issues, photos) before InspectionItemIntake persists it. Create and edit present one InspectionItemFormViewController; that screen owns chrome and Intake. InspectionFormViewModel owns inspection lifecycle only. A confirmed delete of an Inspection saves, and it does not fill a missing id, date, or Stamp. If that save does not hold, the Inspection is still there. Abandon deletes and does not save.
_Avoid_: ViewModel, mapper, draft, InspectionFormViewController, InspectionItemEditViewController

**Customer**:
The company site an Inspector inspects. A Customer, its Inspections, and their InspectionItems carry a Stamp. Device search shows that Customer's name and site only while this Session exists.
_Avoid_: account, client, company account

**Postal lines**:
The street line and the city line from street, city, state, and zip. The city line reads City, ST ZIP and stands when the street is empty. One line joins them as street, City, ST ZIP. No parts is no line.
_Avoid_: the street alone, site

**Staged delete**:
The latest confirmed deletion of a Customer that can still be undone, and only while it is staged. It finishes after five seconds, when another Customer is staged, or when the user starts another directory read. A read already in flight does not finish it, and releasing the directory does not finish it. If the save does not hold, that Customer is still there, and staging the next Customer still stands.
_Avoid_: swipe timer, pending delete slot

**CustomerFormState**:
The in-memory form for one Customer (name, site, contact, address, SiteRacking, SiteDocuments) before CustomerIntake persists it.
_Avoid_: ViewModel, mapper, Add/Edit form

**SiteRacking**:
Optional installed-equipment profile on a Customer: Site Information, Load Information, Upright Frames, Beams, Wire Decks, Cross Bars, Safety Clips, Anchors, and Row Spacers. Hardware types (except Site Information, Load Information, and Safety Clips) are standardized (one spec that names a manufacturer) or mixed (several), a spec with no manufacturer name does not count, and the profile is not an Issue or an Inspection.
_Avoid_: inventory, rack layout, Issue, Inspection snapshot, DamageComponent

**SiteDocument**:
An optional photo or PDF on a Customer. At most five, each at most 10 MB. A photo is the JPEG from when it was added. A PDF is file bytes that begin as a PDF. Callers ask for bytes and filename, not storage slots or file URLs.
_Avoid_: attachment, blueprint entity, Customer photo, packed document tuples, the filename as the type

**Manufacturer**:
A catalog name owned by this Session user, chosen on Upright Frames, Beams, Cross Bars, Anchors, and Row Spacers. Shared across that user's Customers, not across inspectors. Not the Wire Decks manufacturer list.
_Avoid_: brand, vendor, company-wide catalog

**WireDeckManufacturer**:
A catalog name for wire-deck makers (Nashville Wire, J&L Wire, ITC, Worldwide, Little Giant (Brennan), Hallowell, Husky, Interlake Mecalux, Steel King, Ridg-U-Rak, plus user additions), owned by this Session user.
_Avoid_: Manufacturer catalog, brand, vendor

**DeckType**:
A catalog name for deck construction (Upturned WF, Inside WF, Flat Flush, Inverted Flare, Inverted U-Channel, Standard U-Channel, Flared Channel, Welded Wire Decking, plus user additions), owned by this Session user.
_Avoid_: wireDeck Issue flag, deck material enum in Issues

**CustomerIntake**:
The iOS module at the seam between CustomerFormState and Customer, in both directions (create, update, hydrate).
_Avoid_: mapper, AddCustomerViewController, EditCustomerViewController

**Session**:
The logged-in user's id on iOS, owned by UserManager. The Create Account button starts one. Entity `userId` attributes are data stamped from session, not session itself. Password writes (create, change, reset) go through UserManager. Screens do not read `currentUserEmail` or `isLoggedIn`. Wipe uses verify-without-login, not `authenticateUser`. Wipe ends Session through UserManager.
_Avoid_: Account, CoreDataManager.currentUserID, PasswordRecoveryManager hashing, duplicate PBKDF2, UserDefaults Session keys outside UserManager, LastUser

**Stamp**:
The Session's user id written on a Customer, Inspection, or InspectionItem. This phone shows a record only when the Stamp is this Session. The web shows a record that has a Stamp and does not learn the Session id. A record with no Stamp is not visible on either.
_Avoid_: Apple ID, CloudKit user record name, Inspector

**Sync**:
This phone's exchange of Session records with iCloud. It is Not started, Syncing, Synced, or Sync paused.
_Avoid_: Active, iCloud status, CloudKit status, sync status

**Pending sync**:
A Customer recorded while Sync is paused, still only on this phone. A later Synced result ends it for every such Customer on this phone. It is not a state of Sync.
_Avoid_: failed sync, unsynced, Sync paused, a 24-hour window

**Security Answer**:
A secret that travels with the Session to the Inspector's other phones and resets its password. It is not an inspection record. The question text is only the prompt. A wrong guess counts toward that phone's Email lock.
_Avoid_: recovery code, backup password, Access Code, Session password

**Email**:
The address a Session is opened with. Session opening trims it, and the whole trimmed value must be an address. That trimmed value is the one looked up and stored. A field that trims to nothing is empty on the screen. Login, account creation, recovery, and reset refuse anything else before the Email lock, and that refusal is not a miss.
_Avoid_: Inspector, Apple ID, Inspector Name, a match anywhere inside the text

**Email lock**:
This phone's 15-minute refusal of one email after five wrong login passwords or wrong Security Answers, counted together. A login for an unknown email, and a reset when no Security Answer is stored, count as a miss. A reset for an unknown email does not count, and a password write that fails does not count. The lock ends when the time passes. A correct login, or a reset that has written the new password, clears the count only while the email is not locked. A quiet 30 minutes clears an unlocked count. A Delete Account password does not change the count, and a verifier that has not arrived is not a miss.
_Avoid_: ban, Delete Account, waiting for the verifier

**LastUser**:
The user id of the last account that held a Session on this device, used for Face ID after logout. It is not the Session: logout keeps it, and Delete Account ends it.
_Avoid_: currentUserEmail, session email, remembered login, Face ID as Session

**Inspector**:
The Apple ID entitled by one Access Code. The same Apple ID on another device is the same Inspector. A different Apple ID is not. An Inspector has one Session.
_Avoid_: email, Session, company, device, beta tester

**Inspector Name**:
The name this device prints on Reports, where Reports label it Inspector Name. It does not travel with the Session. Logout keeps it, and Delete Account forgets it.
_Avoid_: inspector information, username, Apple ID

**Company Information**:
The company name, address, and phone this device prints on Reports. They are not a shared company account, and they do not travel with the Session. Logout keeps them, and Delete Account forgets them.
_Avoid_: Customer, company account, shared company

**Access Code**:
A credential issued for exactly one Inspector before any Claim. Whoever has the code holds its Claim, including after it is bound to an Apple ID. Distinct from the password on a Session.
_Avoid_: promo code, offer code, Apple redemption code, license key, company code, device license

**Claim**:
The binding of one Access Code to one Inspector. It follows the code. sessionReady records that a Session exists for that Claim. A Session may already exist on this phone before that record is updated, and the Inspector still enters the app. Until that record is updated, the Claim does not yet say so.
_Avoid_: redemption, login, registration, Session

**Retired**:
An Access Code whose Claim has been ended. It cannot be Claimed again. Inspections stay with that Inspector, who can Claim a newly issued Access Code.
_Avoid_: revoked, expired, suspended, reusable code, remote wipe, permanent ban, Delete Account

**Delete Account**:
The end of the Session on this device: its customers, inspections, photos, site documents, Manufacturer, WireDeckManufacturer, and DeckType catalogs, the company and inspector names on Reports, the Security Answer, and LastUser, including iCloud copies of those records. It stays unfinished until iCloud has accepted the deletions and sessionReady on the Claim is cleared. The Claim remains. The same Inspector can start a new Session only after that. Another phone on that Inspector keeps its Session until those records disappear.
_Avoid_: Clear All Data, wipe, logout, Retire
