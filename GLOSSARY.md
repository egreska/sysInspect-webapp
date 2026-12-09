# Systems Inspector

Who is logged in on this phone, and who was here last.

## Language

**Inspector**:
The Apple ID that claimed the Access Code. The same Apple ID on another device is the same Inspector. One Inspector has one Session.
_Avoid_: device, email

**Session**:
The id of the user who is logged in on this phone. While a Session is present, that user is logged in.
_Avoid_: logged-in flag, session email

**LastUser**:
The id of the user who last held a Session on this phone. Logout leaves it so Face ID can resume that account.
_Avoid_: Session, logged-in user

**Stamp**:
The Session id carried on a Customer, an Inspection, or an InspectionItem.
_Avoid_: user id, owner

## Reports

**Choices**:
The Inspections a Report is picked from. Each one carries this Session's stamp. Narrowing and order change which appear, and in what order. They are not one Customer's inspection history.
_Avoid_: session Customer read, session records
