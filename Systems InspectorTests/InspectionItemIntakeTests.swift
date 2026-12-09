//
//  InspectionItemIntakeTests.swift
//  Systems InspectorTests
//

import CoreData
import UIKit
import XCTest
@testable import Systems_Inspector

final class InspectionItemIntakeTests: XCTestCase {

    var container: NSPersistentContainer!
    var context: NSManagedObjectContext!
    var sessionDefaults: SessionTestDefaults!

    override func setUp() {
        super.setUp()
        sessionDefaults = SessionTestDefaults()
        sessionDefaults.install()
        UserManager.shared.startSession(userId: UUID())
        guard let model = NSManagedObjectModel.mergedModel(from: [Bundle(for: CoreDataManager.self)]) else {
            XCTFail("Missing Core Data model")
            return
        }
        container = NSPersistentContainer(name: "Systems_Inspector", managedObjectModel: model)
        let description = NSPersistentStoreDescription()
        description.type = NSInMemoryStoreType
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in
            loadError = error
        }
        XCTAssertNil(loadError, "In-memory store failed to load: \(String(describing: loadError))")
        context = container.viewContext
    }

    override func tearDown() {
        sessionDefaults.uninstall()
        sessionDefaults = nil
        context = nil
        container = nil
        super.tearDown()
    }

    private func savedItem(
        into inspection: Inspection,
        form: InspectionItemFormState,
        sequenceNumber: Int32? = nil
    ) -> InspectionItem {
        guard let item = InspectionItemIntake.create(into: inspection, form: form, sequenceNumber: sequenceNumber) else {
            fatalError("Expected the save to hold")
        }
        return item
    }

    private func makeInspection() -> Inspection {
        let inspection = Inspection(context: context)
        inspection.id = UUID()
        inspection.userId = UserManager.shared.sessionUserId
        return inspection
    }

    private func pixelImage(_ color: UIColor = .red) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }

    private func entryBytes(for images: [UIImage]) -> [Data] {
        images.compactMap { $0.jpegData(compressionQuality: 0.8) }
    }

    private func entered(_ images: [UIImage]) -> [InspectionItemFormState.Photo] {
        zip(images, entryBytes(for: images)).map { InspectionItemFormState.Photo(image: $0.0, jpeg: $0.1) }
    }

    func testCreateSetsSequenceIssuesAndPhotoData() {
        let inspection = makeInspection()
        let damage = Issue.Path(segments: ["Upright", "Front", "Damage"])
        let form = InspectionItemFormState(
            location: "  Aisle 1  ",
            bayNumber: " B2 ",
            importance: .needsImmediateAttention,
            comments: "Dented",
            issues: [damage],
            photos: entered([pixelImage()]),
            photosChanged: true
        )
        let item = savedItem(into: inspection, form: form, sequenceNumber: 7)
        XCTAssertEqual(item.sequenceNumber, 7)
        XCTAssertEqual(item.location, "Aisle 1")
        XCTAssertEqual(item.bayNumber, "B2")
        XCTAssertEqual(
            item.recordedIssues(),
            [
                Issue.Path(segments: ["Upright"]),
                Issue.Path(segments: ["Upright", "Front", "Damage"])
            ]
        )
        XCTAssertFalse(item.recordedIssues().contains(Issue.Path(segments: ["Beam"])))
        XCTAssertEqual(item.photoCount, 1)
        XCTAssertEqual(item.photoBytes().count, 1)
        XCTAssertNil(item.value(forKey: "photoURL"))
        XCTAssertEqual(item.inspection, inspection)
    }

    func testUpdateReplacesRecordedIssues() {
        let inspection = makeInspection()
        let upright = Issue.Path(segments: ["Upright"])
        let beam = Issue.Path(segments: ["Beam"])
        let created = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "A",
                issues: [upright]
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(created.recordedIssues(), [upright])
        InspectionItemIntake.update(
            created,
            form: InspectionItemFormState(
                location: "B",
                issues: [beam]
            )
        )
        XCTAssertEqual(created.recordedIssues(), [beam])
        XCTAssertEqual(created.location, "B")
    }

    func testReverseRoundTripsNestedIssue() {
        let item = InspectionItem(context: context)
        let beamFront = Issue.Path(segments: ["Beam", "Front damage"])
        item.replaceIssues([beamFront])
        let selected = item.recordedIssues()
        XCTAssertTrue(selected.contains(Issue.Path(segments: ["Beam"])))
        XCTAssertTrue(selected.contains(beamFront))
        let inspection = makeInspection()
        let roundTrip = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "C",
                issues: selected
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(roundTrip.recordedIssues(), selected)
    }

    func testRemoveClearsPhoto() {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "D",
                photos: entered([pixelImage()]),
                photosChanged: true
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(item.photoCount, 1)
        InspectionItemIntake.update(
            item,
            form: InspectionItemFormState(
                location: "D",
                photos: [],
                photosChanged: true
            )
        )
        XCTAssertEqual(item.photoCount, 0)
        XCTAssertTrue(item.photoBytes().isEmpty)
    }

    func testSetFillsFiveSlotsAndDropsExtras() {
        let inspection = makeInspection()
        let images = (0..<6).map { _ in pixelImage() }
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "E",
                photos: entered(images),
                photosChanged: true
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(item.photoCount, 5)
        XCTAssertEqual(item.photoBytes().count, 5)
    }

    func testPhotoCountUsesURLWithoutRequiringFileOnDisk() {
        let item = InspectionItem(context: context)
        item.id = UUID()
        item.setValue("/tmp/systems-inspector-missing.jpg", forKey: "photoURL")
        item.setValue("/tmp/systems-inspector-missing-2.jpg", forKey: "photoURL2")
        XCTAssertNil(item.storedPhotoCount)
        XCTAssertEqual(item.photoCount, 0)
        item.fillStoredPhotoCountIfNeeded()
        XCTAssertEqual(item.photoCount, 2)
        XCTAssertTrue(item.hasPhoto)
    }

    func testPhotoCountSeesPhotoDataWhenURLIsMissing() {
        let item = InspectionItem(context: context)
        item.id = UUID()
        item.setValue(Data([0xFF, 0xD8, 0xFF]), forKey: "photoData3")
        XCTAssertTrue(item.hasPhoto)
        XCTAssertNil(item.storedPhotoCount)
        item.fillStoredPhotoCountIfNeeded()
        XCTAssertEqual(item.photoCount, 1)
    }

    func testPhotoCountDoesNotReadALargeBlobUntilFilledIn() {
        let item = InspectionItem(context: context)
        item.id = UUID()
        item.setValue(Data(repeating: 1, count: 2_000_000), forKey: "photoData")
        item.setValue("/tmp/systems-inspector-slot0.jpg", forKey: "photoURL")
        let start = CFAbsoluteTimeGetCurrent()
        XCTAssertEqual(item.photoCount, 0)
        item.fillStoredPhotoCountIfNeeded()
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        XCTAssertEqual(item.photoCount, 1)
        XCTAssertLessThan(elapsed, 0.05)
    }

    func testRemovingMiddlePhotoCompactsSlots() {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "F",
                photos: entered([pixelImage(.red), pixelImage(.green), pixelImage(.blue)]),
                photosChanged: true
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(item.photoCount, 3)
        InspectionItemIntake.update(
            item,
            form: InspectionItemFormState(
                location: "F",
                photos: entered([pixelImage(.red), pixelImage(.blue)]),
                photosChanged: true
            )
        )
        XCTAssertEqual(item.photoCount, 2)
        XCTAssertEqual(item.photoBytes().count, 2)
    }

    func testUnchangedDoesNotClearExistingPhotos() {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "G",
                photos: entered([pixelImage(), pixelImage(.blue)]),
                photosChanged: true
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(item.photoCount, 2)
        InspectionItemIntake.update(
            item,
            form: InspectionItemFormState(location: "G2")
        )
        XCTAssertEqual(item.location, "G2")
        XCTAssertEqual(item.photoCount, 2)
        XCTAssertEqual(item.photoBytes().count, 2)
    }

    func testCreateIgnoresPhotosWhenNotChanged() {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "H",
                photos: entered([pixelImage()]),
                photosChanged: false
            ),
            sequenceNumber: 1
        )
        XCTAssertEqual(item.photoCount, 0)
    }

    func testUpdateFillsMissingUserId() {
        let userId = UUID()
        UserManager.shared.startSession(userId: userId)
        let inspection = makeInspection()
        let item = InspectionItem(context: context)
        inspection.addToItems(item)
        XCTAssertNil(item.userId)
        InspectionItemIntake.update(
            item,
            form: InspectionItemFormState(location: "E")
        )
        XCTAssertEqual(item.userId, userId)
    }

    func testHydrateCopiesFieldsIssuePathsAndPhotosWithoutMarkingChanged() {
        let inspection = makeInspection()
        let damage = Issue.Path(segments: ["Upright", "Front", "Damage"])
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).image { ctx in
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        UserManager.shared.startSession(userId: UUID())
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "Aisle",
                bayNumber: "B2",
                importance: .needsImmediateAttention,
                comments: "Dented",
                issues: [damage],
                photos: entered([image]),
                photosChanged: true
            ),
            sequenceNumber: 1
        )

        let form = InspectionItemIntake.formState(from: item)
        XCTAssertEqual(form.photos.count, item.photoBytes().compactMap { UIImage(data: $0) }.count)
        XCTAssertEqual(form.location, "Aisle")
        XCTAssertEqual(form.bayNumber, "B2")
        XCTAssertEqual(form.importance, .needsImmediateAttention)
        XCTAssertEqual(form.comments, "Dented")
        XCTAssertTrue(form.issues.contains(damage))
        XCTAssertEqual(form.photos.count, 1)
        XCTAssertFalse(form.photosChanged)
    }

    func testHydrateCanSkipPhotoDecode() {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(
                location: "Aisle",
                photos: entered([pixelImage()]),
                photosChanged: true
            ),
            sequenceNumber: 1
        )
        let form = InspectionItemIntake.formState(from: item, includingPhotos: false)
        XCTAssertEqual(form.location, "Aisle")
        XCTAssertTrue(form.photos.isEmpty)
        XCTAssertFalse(form.photosChanged)
    }

    func testDecodedPhotosDropBytesThatAreNotImages() async throws {
        let jpeg = try XCTUnwrap(pixelImage().jpegData(compressionQuality: 0.8))
        let images = await InspectionItemIntake.decodedPhotos(from: [Data([0x01, 0x02]), jpeg])
        XCTAssertEqual(images.count, 1)
    }

    func testUpdateWritesTheFormJPEG() throws {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(location: "A", photosChanged: false),
            sequenceNumber: 1
        )
        let jpeg = try XCTUnwrap(pixelImage(.blue).jpegData(compressionQuality: 0.8))
        InspectionItemIntake.update(
            item,
            form: InspectionItemFormState(
                location: "B",
                photos: [InspectionItemFormState.Photo(image: pixelImage(), jpeg: jpeg)],
                photosChanged: true
            )
        )
        XCTAssertEqual(item.location, "B")
        XCTAssertEqual(item.photoBytes(), [jpeg])
    }

    func testHydrateSkipsABlobThatIsNotAnImage() throws {
        let item = InspectionItem(context: context)
        item.id = UUID()
        item.setValue(Data([0x01, 0x02]), forKey: "photoData")
        let data = try XCTUnwrap(pixelImage().jpegData(compressionQuality: 0.8))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("si-hydrate-\(UUID().uuidString).jpg")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        item.setValue(url.path, forKey: "photoURL")

        XCTAssertEqual(InspectionItemIntake.formState(from: item).photos.count, 0)
    }

    func testHydrateCriticalBecomesImmediateAndSaveWritesTheGlossaryPhrase() {
        let inspection = makeInspection()
        let item = InspectionItem(context: context)
        item.importance = "Critical"
        item.location = "Aisle"
        inspection.addToItems(item)

        let form = InspectionItemIntake.formState(from: item)
        XCTAssertEqual(form.importance, .needsImmediateAttention)

        InspectionItemIntake.update(item, form: form)
        XCTAssertEqual(item.importance, "Needs immediate attention")
    }

    func testCreateAssignsNextSequenceWhenOmitted() {
        let inspection = makeInspection()
        let first = savedItem(
            into: inspection,
            form: InspectionItemFormState(location: "A")
        )
        let second = savedItem(
            into: inspection,
            form: InspectionItemFormState(location: "B")
        )
        XCTAssertEqual(first.sequenceNumber, 1)
        XCTAssertEqual(second.sequenceNumber, 2)
    }

    func testCreateReturnsNilWhenTheSaveDoesNotHold() throws {
        let inspection = makeInspection()
        try context.save()
        let other = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        other.persistentStoreCoordinator = container.persistentStoreCoordinator
        let remote = try XCTUnwrap(other.existingObject(with: inspection.objectID) as? Inspection)
        remote.inspectorName = "Other"
        try other.save()
        inspection.inspectorName = "Stale"
        let item = InspectionItemIntake.create(
            into: inspection,
            form: InspectionItemFormState(location: "A"),
            sequenceNumber: 1
        )
        XCTAssertNil(item)
        XCTAssertEqual(inspection.items?.count, 0)
    }

    func testUpdateReturnsFalseWhenTheSaveDoesNotHold() throws {
        let inspection = makeInspection()
        let item = savedItem(
            into: inspection,
            form: InspectionItemFormState(location: "A"),
            sequenceNumber: 1
        )
        let other = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        other.persistentStoreCoordinator = container.persistentStoreCoordinator
        let remote = try XCTUnwrap(other.existingObject(with: item.objectID) as? InspectionItem)
        remote.location = "Other"
        try other.save()
        XCTAssertFalse(InspectionItemIntake.update(item, form: InspectionItemFormState(location: "From form")))
        XCTAssertEqual(item.location, "A")
    }

    func testCreateInsertsNothingWithoutASession() {
        UserManager.shared.clearSession()
        let inspection = makeInspection()
        inspection.userId = UUID()
        let item = InspectionItemIntake.create(
            into: inspection,
            form: InspectionItemFormState(location: "A"),
            sequenceNumber: 1
        )
        XCTAssertNil(item)
        XCTAssertEqual(inspection.items?.count ?? 0, 0)
    }

    func testCreateInsertsNothingOntoAnInspectionWithNoStamp() {
        let inspection = Inspection(context: context)
        inspection.id = UUID()
        let item = InspectionItemIntake.create(
            into: inspection,
            form: InspectionItemFormState(location: "A"),
            sequenceNumber: 1
        )
        XCTAssertNil(item)
        XCTAssertEqual(inspection.items?.count ?? 0, 0)
    }
}
