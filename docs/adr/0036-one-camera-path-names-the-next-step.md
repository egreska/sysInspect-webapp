# One camera path names the next step

The site sheet and the InspectionItem form share one path for the camera. It does not present and it does not read the device. The screen passes whether a camera exists, the authorization status, and, after Continue, whether iOS granted access. The path names the next step. Each screen supplies its explain message and its Settings message, presents the alert, asks iOS on the main thread, and presents its own picker. Shared titles and buttons travel with the step: Camera, Not Now, Continue, Camera Access, Cancel, Open Settings. Camera sentences stay on the site sheet (ADR-0024). Item-form chrome stays on that screen (ADR-0006).

Missing hardware is unavailable. The item form says "Camera is not available." The site sheet stays silent. Authorized, or a grant, presents that screen's camera. Not determined explains first. Not Now stops. Continue asks iOS, then the path is asked again with the grant. Denied, restricted, an unknown status, or a refusal shows Settings and does not open the camera. Open Settings uses the settings URL when it can be built.

The item form still stops at five photos before any of this. Library and Files stay on the site sheet. Photo bytes stay where they are.

**Considered options:** Leave the two switches, including the item form treating an unknown status as unavailable. Make both screens speak when the hardware is missing. Let the path present the alerts through a presenter. One path names the step (chosen).

**Consequences:** Do not open the camera for an unknown status. Do not add a missing-hardware sentence to the site sheet. Do not move the explain or Settings messages off the screens. Do not fold the photo cap, Library, or Files into the path. Do not add a port. Tests pass a status, or a grant, and see the step.
