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

## Site Racking

**Manufacturer list**:
The manufacturers an inspector can pick for a racking part. **Upright Frames** and **Beams** share one list. **Wire Decks**, **Cross Bars**, **Anchors**, and **Row Spacers** each have their own.
_Avoid_: catalog, component list

**Custom manufacturer**:
A manufacturer name an inspector adds to a **Manufacturer list**.
_Avoid_: added manufacturer, extra brand

**Upright Frames**:
The vertical frames on a site's racking. They share a **Manufacturer list** with **Beams**.

**Beams**:
The horizontal members on a site's racking. They share a **Manufacturer list** with **Upright Frames**.

**Wire Decks**:
The decking on a site's racking. Wire Decks have their own **Manufacturer list**.

**Cross Bars**:
The bars that span a site's racking. Cross Bars have their own **Manufacturer list**.

**Anchors**:
The fasteners that hold a site's racking down. Anchors have their own **Manufacturer list**.

**Row Spacers**:
The spacers between rows of a site's racking. Row Spacers have their own **Manufacturer list**.

**Safety Clips**:
Whether clips are present on the site, and how many are needed. Safety Clips has no **Manufacturer list**.
_Avoid_: Cross Bars
