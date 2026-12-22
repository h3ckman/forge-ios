// SPDX-License-Identifier: AGPL-3.0-only
import CaptureKit
import Foundation
import Testing
import ProjectFormat
import ProjectStore
import Sampo3DGeometry
@testable import Forge

@Suite("Create: capture session and prompts (forge D-45)") @MainActor
struct CreateTests {
    let posix = Locale(identifier: "en_US_POSIX")

    @Test func promptsFollowTheDescription() {
        let hook = DimensionPrompt.suggested(for: "A hook for a rail", answered: [])
        #expect(hook.first == .holdsWidth)
        let box = DimensionPrompt.suggested(for: "a box with a lid", answered: [])
        #expect(box.first == .insideSize)
        let plain = DimensionPrompt.suggested(for: "something", answered: [])
        #expect(plain == [.width, .depth, .height])
        let answered = DimensionPrompt.suggested(for: "something", answered: ["width", "depth"])
        #expect(answered == [.height])
        #expect(DimensionPrompt.suggested(for: "a wall bracket with screw holes", answered: [], limit: 10).count == 6)
    }

    @Test func readingsSayWhereTheyCameFrom() {
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .typed), locale: posix) == "measured")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .lidar, toleranceMM: 8), locale: posix) == "LiDAR ±8 mm")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .scan, toleranceMM: 1.5), locale: posix) == "scan ±1.5 mm")
        #expect(ReadingText.source(DimensionReading(valueMM: 42, source: .aiInferred), locale: posix) == "AI-inferred")
        #expect(ReadingText.value(42, locale: posix) == "42.0 mm")
    }

    @Test func readingsJoinTheirDimension() {
        let session = CaptureSession()
        session.pendingMeasurement = .init(valueMM: 27, toleranceMM: 9)
        session.commitPending(label: "", prompt: .holdsWidth)
        session.addTyped(25.2, label: "", prompt: .holdsWidth)
        session.addTyped(40, label: "Lip")
        session.addTyped(41, label: "lip")
        #expect(session.record.dimensions.count == 2)
        #expect(session.record.dimensions[0].best?.valueMM == 25.2)
        #expect(session.record.dimensions[0].best?.source == .typed)
        #expect(session.record.dimensions[1].readings.count == 2)
        #expect(session.pendingMeasurement == nil)
        #expect(!session.prompts.contains(.holdsWidth))
    }

    /// 23.7 mm ±10 mm can't tell a fit from a miss: it's kept, flagged, and still wanted.
    @Test func aReadingTooUncertainToUseLeavesItsDimensionWanted() throws {
        let session = CaptureSession()
        session.pendingMeasurement = .init(valueMM: 23.7, toleranceMM: 10)
        session.commitPending(label: "", prompt: .width)
        let reading = try #require(session.record.dimensions.first?.best)
        #expect(ReadingText.isTooUncertain(reading))
        #expect(session.prompts.contains(.width))
        session.addTyped(24.1, label: "", prompt: .width)
        #expect(!session.prompts.contains(.width))
        #expect(!ReadingText.isTooUncertain(DimensionReading(valueMM: 120, source: .lidar, toleranceMM: 10)))
    }

    /// *Use* with depth and height too uncertain: each shows once, as a dimension with its
    /// warning, not again as an empty row for its prompt (forge-ios#227).
    @Test func aDimensionTooUncertainIsListedOnce() {
        let session = CaptureSession()
        session.description = "Tape measure"
        session.use(ObjectSize(widthMM: 117.3, depthMM: 79.6, heightMM: 25.9, toleranceMM: 17))
        #expect(session.prompts.contains(.height))
        #expect(!session.promptsWithoutRows.contains(.depth))
        #expect(!session.promptsWithoutRows.contains(.height))
        #expect(!session.promptsWithoutRows.contains(.width))
        let labels = session.record.dimensions.map(\.label) + session.promptsWithoutRows.map(\.label)
        #expect(Set(labels).count == labels.count)
    }

    @Test func millimeterFieldsTakeEitherDecimalSeparator() {
        #expect(MillimeterField.parse("25.4") == 25.4)
        #expect(MillimeterField.parse(" 25,4 ") == 25.4)
        #expect(MillimeterField.parse("0") == nil)
        #expect(MillimeterField.parse("-3") == nil)
        #expect(MillimeterField.parse("abc") == nil)
    }

    @Test func savingMakesAProjectWithItsCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-\(UUID().uuidString)")
        let session = CaptureSession.sample()
        try session.addPhoto(Data([0xFF, 0xD8, 0xFF]))
        let project = try await session.save(to: .onThisDevice(root))

        #expect(project.lastPathComponent == "A hook for a 25 mm rail that holds a")
        let capture = project.appendingPathComponent("captures/2026-12-10T1532")
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: capture.appendingPathComponent("capture.json")))
        #expect(record.dimensions.count == 3)
        #expect(record.photos.map(\.file) == ["photos/photo-001.heic"])
        #expect(FileManager.default.fileExists(atPath: capture.appendingPathComponent("photos/photo-001.heic").path))
        let forgeFile = try JSONDecoder.forge.decode(ForgeProjectFile.self, from: Data(contentsOf: project.appendingPathComponent("forge.json")))
        #expect(forgeFile.captures == ["captures/2026-12-10T1532"])
        #expect(!FileManager.default.fileExists(atPath: session.staging.path))

        let library = try ProjectScanner.scan(root: root)
        #expect(library.projects.map(\.name) == [project.lastPathComponent])
    }

    /// Part's photos keep their depth in `depth/` (out of `photos/`, which reconstruction
    /// reads whole), and the record says where; it survives the save (E3).
    @Test func photosKeepTheirDepth() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-\(UUID().uuidString)")
        let session = CaptureSession.sample()
        let frame = SyntheticFrames.frame(at: 0.3, withImage: false)
        try session.addPhoto(EnginePhoto(data: Data([0xFF, 0xD8, 0xFF]), depth: PhotoDepth(frame: frame)))
        try session.addPhoto(EnginePhoto(data: Data([0xFF, 0xD8, 0xFF])))

        #expect(session.record.photos[0].depth == CapturePhotoDepth(file: "depth/photo-001.png", intrinsics: "depth/photo-001.json"))
        #expect(session.record.photos[1].depth == nil)
        let photos = try FileManager.default.contentsOfDirectory(atPath: session.stagedCaptureFolder.appendingPathComponent("photos").path)
        #expect(photos.sorted() == ["photo-001.heic", "photo-002.heic"])

        let project = try await session.save(to: .onThisDevice(root))
        let capture = project.appendingPathComponent("captures/2026-12-10T1532")
        let depth = try PhotoDepth.read(png: Data(contentsOf: capture.appendingPathComponent("depth/photo-001.png")),
                                        intrinsics: Data(contentsOf: capture.appendingPathComponent("depth/photo-001.json")))
        #expect(depth.map.width == frame.depth?.width)
        #expect(depth.imageSize == frame.imageSize)
    }

    /// One AI level per capture, whatever the goal, capped by the tier.
    @Test func theAILevelIsPerCaptureAndFollowsTheTier() {
        let none = CaptureSession(tier: .none)
        #expect(none.goal == .part)
        #expect(none.aiAssistance == .off)
        none.aiAssistance = .lead
        #expect(none.aiAssistance == .off)

        let onDevice = CaptureSession(tier: .onDevice)
        #expect(onDevice.aiAssistance == .help)          // the default
        onDevice.aiAssistance = .lead
        #expect(onDevice.aiAssistance == .help)          // Lead, capped
        onDevice.aiAssistance = .off
        onDevice.goal = .scan
        #expect(onDevice.aiAssistance == .off)           // the choice stays with the capture

        let cloud = CaptureSession(tier: .cloud)
        cloud.aiAssistance = .lead
        cloud.goal = .scan
        #expect(cloud.aiAssistance == .lead)
    }

    /// A capture saved with one of the old modes opens with its goal and AI level.
    @Test func aSavedCaptureOpensWithItsGoal() {
        let session = CaptureSession(record: CaptureRecord(goal: .scan, aiAssistance: .off), tier: .cloud)
        #expect(session.goal == .scan)
        #expect(session.aiAssistance == .off)
    }

    /// Undo while measuring takes back the last camera measurement, and only that.
    @Test func undoTakesBackTheLastMeasurement() {
        let session = CaptureSession()
        session.addTyped(25, label: "Rail")
        session.pendingMeasurement = .init(valueMM: 42, toleranceMM: 6)
        session.commitPending(label: "Width")
        #expect(session.record.dimensions.count == 2)
        session.undoLastMeasurement()
        #expect(session.record.dimensions.map(\.label) == ["Rail"])
        session.undoLastMeasurement()
        #expect(session.record.dimensions.count == 1)
    }

    /// Suggested values wait for keep or clear; clearing removes the value, keeping leaves it.
    @Test func suggestedValuesAreKeptOrCleared() throws {
        let session = CaptureSession()
        let kept = DimensionReading(valueMM: 18, source: .aiInferred, aiProvider: "Apple on device")
        let cleared = DimensionReading(valueMM: 3.2, source: .aiInferred, aiProvider: "Apple on device")
        session.add(kept, label: "Hook depth")
        session.add(cleared, label: "Wall thickness")
        session.markForReview([kept.id, cleared.id])
        let depth = try #require(session.record.dimensions.first)
        #expect(session.readingToReview(in: depth.id)?.id == kept.id)
        session.keepAIValue(kept.id)
        #expect(session.readingToReview(in: depth.id) == nil)
        #expect(session.record.dimensions.first?.best?.valueMM == 18)
        let wall = try #require(session.record.dimensions.last)
        session.clearAIValue(cleared.id, from: wall.id)
        #expect(session.record.dimensions.map(\.label) == ["Hook depth"])
        #expect(session.aiValuesToReview.isEmpty)
    }

    /// Create opens on the camera; after that, as it was last left (forge-ios#175).
    @Test func createOpensOnTheCameraThenAsLastLeft() {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: CreatePage.defaultsKey)
        defer { defaults.set(saved, forKey: CreatePage.defaultsKey) }
        defaults.removeObject(forKey: CreatePage.defaultsKey)
        #expect(CreatePage.lastShown == .camera)
        defaults.set(CreatePage.typing.rawValue, forKey: CreatePage.defaultsKey)
        #expect(CreatePage.lastShown == .typing)
    }

    @Test func thePanelIsTitledWithTheDescription() {
        #expect(PanelTitle.text(for: "  wall holder for this tape measure ") == "wall holder for this tape measure")
        #expect(PanelTitle.text(for: " ") == String(localized: "New Part"))
    }

    @Test func aiReadingsSayAI() {
        let corrected = DimensionReading(valueMM: 41, source: .lidar, toleranceMM: 2, ai: true)
        #expect(ReadingText.full(corrected, locale: posix) == "41.0 mm, LiDAR ±2 mm, AI-corrected")
        #expect(ReadingText.full(DimensionReading(valueMM: 6, source: .aiInferred), locale: posix) == "6.0 mm, AI-inferred")
    }

    @Test func theGoalAndAILevelAreSavedWithTheCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("create-\(UUID().uuidString)")
        let session = CaptureSession.sample()
        session.tier = .onDevice
        session.goal = .scan
        session.aiAssistance = .off
        let project = try await session.save(to: .onThisDevice(root))
        let file = project.appendingPathComponent("captures/2026-12-10T1532/capture.json")
        let record = try JSONDecoder.forge.decode(CaptureRecord.self, from: Data(contentsOf: file))
        #expect(record.goal == .scan)
        #expect(record.aiAssistance == .off)
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        #expect(json?["goal"] as? String == "scan")
        #expect(json?["mode"] == nil)
    }
}

/// *Make It* for parts (forge-ios#227): a shape from the description or the person's choice,
/// sized from the capture, built by its generator in Sampo3D's core as one closed shell per part.
@Suite("Create: making a part") @MainActor
struct MakeAPartTests {
    let units = DisplayUnits(length: .millimeters, locale: Locale(identifier: "en_US"))

    @Test func theDescriptionPicksTheShape() {
        #expect(PartShape.matching("A spacer between the shelf and the wall") == .spacer)
        #expect(PartShape.matching("a box with a lid for SD cards") == .box)
        #expect(PartShape.matching("A holder for pens") == .holder)
        #expect(PartShape.matching("A replacement for the foot") == .block)
        #expect(PartShape.matching("Tape measure") == nil)
    }

    @Test func itSaysWhatsMissingThenIsReady() {
        let session = CaptureSession()
        session.description = "A spacer"
        #expect(session.partPlan.missing == [.outerDiameter, .holeDiameter, .height])
        #expect(session.prompts == [.outerDiameter, .holeDiameter, .height])
        session.addTyped(12, label: "", prompt: .outerDiameter)
        session.addTyped(5.5, label: "", prompt: .holeDiameter)
        #expect(session.partPlan.blocker(units: units)?.contains("overall height") == true)
        session.addTyped(10, label: "", prompt: .height)
        #expect(session.partPlan.isReady)
        session.addTyped(12, label: "", prompt: .holeDiameter)
        #expect(!session.partPlan.isReady)
        #expect(session.partPlan.findings.map(\.key) == ["spacer.hole_too_wide"])
        #expect(session.partPlan.problem(units: units) == "Make the hole at most 11 mm wide: 1 mm smaller than the outside, so the wall holds.")
    }

    /// *Use* on the camera gives width, depth and height; a box takes its inside from them.
    @Test func theCamerasSizeStandsInForTheShapesOwn() {
        let session = CaptureSession()
        session.use(ObjectSize(widthMM: 84, depthMM: 45, heightMM: 30, toleranceMM: 4))
        #expect(session.partPlan.shape == nil)
        session.partShape = .box
        let plan = session.partPlan
        #expect(plan.isReady)
        #expect(plan.values[DimensionPrompt.insideSize.id] == 80)
        #expect(plan.values[DimensionPrompt.insideHeight.id] == 28)
        #expect(plan.generatorValues == ["inner_width": 80, "inner_depth": 41, "inner_height": 28])
    }

    /// A holder shorter than its floor and a millimeter of room can't hold anything: the core
    /// says so, in words, rather than making it taller.
    @Test func aHolderTooShallowSaysHowTallItMustBe() {
        let plan = PartPlan(shape: .holder, values: [DimensionPrompt.holdsWidth.id: 40, DimensionPrompt.height.id: 2.5],
                            findings: Generators.check("round-holder", values: ["holds_diameter": 40, "height": 2.5]))
        #expect(!plan.isReady)
        #expect(plan.findings.map(\.key) == ["round-holder.too_shallow"])
        #expect(plan.problem(units: units) == "Make it at least 3 mm tall, so there's room inside above its floor.")
    }

    @Test(arguments: PartShape.allCases)
    func everyShapeIsClosed(_ shape: PartShape) async throws {
        let values = Dictionary(uniqueKeysWithValues: shape.prompts.map { ($0.id, $0 == .holeDiameter ? 5.0 : 30.0) })
        let (result, _) = try await PartPlan(shape: shape, values: values).build()
        #expect(!result.parts.isEmpty)
        for part in result.parts {
            #expect(part.stats.isWatertight, "\(shape) \(part.id)")
            #expect(part.stats.volume > 0, "\(shape) \(part.id)")
            #expect(part.stats.bounds?.min.z == 0, "\(shape) \(part.id)")
        }
    }

    /// The sizes Make a Part's parts had before the core built them: a block of its own sizes,
    /// and a holder's cup of 2 mm walls and floor round what it holds plus 0.3 mm.
    @Test func partsKeepTheirSizes() async throws {
        let (block, _) = try await PartPlan(shape: .block, values: ["width": 30, "depth": 20, "height": 10]).build()
        #expect(abs(block.parts[0].stats.volume - 6000) < 1e-3)
        let (holder, _) = try await PartPlan(shape: .holder, values: ["holdsWidth": 40, "height": 40]).build()
        let outside = try #require(holder.size)
        #expect(abs(Double(outside.x) - (40 + 2 * 0.3 + 2 * 2)) < 0.01)
        #expect(abs(Double(outside.z) - 40) < 1e-3)
    }

    /// Box with Lid's two outputs both reach the plate, as objects of their own, side by side.
    @Test func aBoxAndItsLidAreTwoObjectsOnThePlate() async throws {
        let (result, manifest) = try await PartPlan(shape: .box, values: ["insideSize": 60, "insideDepth": 40, "insideHeight": 25]).build()
        let objects = result.plateObjects(named: "SD card box", manifest: manifest)
        #expect(objects.map(\.name) == ["Box", "Lid"])
        let box = try #require(objects.first?.placement), lid = try #require(objects.last?.placement)
        #expect(box.x < 0 && lid.x > 0)
        #expect(abs((lid.x - box.x) - (64 + 10)) < 1e-3)
    }

    @Test func makingSavesTheModelAndItsRunBesideTheCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let session = CaptureSession()
        session.description = "A spacer"
        for (prompt, value) in [(DimensionPrompt.outerDiameter, 12.0), (.holeDiameter, 5.5), (.height, 10)] {
            session.addTyped(value, label: "", prompt: prompt)
        }
        let made = try await GeneratorMaker.make(session.partPlan, from: session, to: .onThisDevice(root))
        #expect(FileManager.default.fileExists(atPath: made.saved.model.path))
        let run = made.saved.model.deletingLastPathComponent().appendingPathComponent(GeneratorMaker.runFileName)
        let record = try JSONDecoder.forge.decode(GeneratorMaker.Run.self, from: Data(contentsOf: run))
        #expect(record.generator.id == "spacer")
        #expect(record.values["hole_diameter"] == 5.5)
        #expect(made.objects.count == 1)
    }
}
