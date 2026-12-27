// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Undo and redo for the plate: whole-plate snapshots. Meshes are shared references, so a
/// snapshot costs a few bytes per object. One gesture or one command is one step.
public struct PlateHistory: Sendable {
    public struct Step: Sendable {
        public var plate: Plate
        public var selection: UUID?
        /// What the step did, for the Undo menu item ("Undo Rotate").
        public var name: String
    }

    public private(set) var undoStack: [Step] = []
    public private(set) var redoStack: [Step] = []
    public var limit = 100

    public init() {}

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var undoName: String? { undoStack.last?.name }
    public var redoName: String? { redoStack.last?.name }

    /// Records the state before a change.
    public mutating func record(_ plate: Plate, selection: UUID?, name: String) {
        undoStack.append(Step(plate: plate, selection: selection, name: name))
        if undoStack.count > limit { undoStack.removeFirst(undoStack.count - limit) }
        redoStack.removeAll()
    }

    /// Moves every step to another printer's bed.
    mutating func move(to machine: MachineDefinition) {
        for i in undoStack.indices { undoStack[i].plate.move(to: machine) }
        for i in redoStack.indices { redoStack[i].plate.move(to: machine) }
    }

    /// Returns the state to go back to, given the current one.
    public mutating func undo(current: Plate, selection: UUID?) -> Step? {
        guard let step = undoStack.popLast() else { return nil }
        redoStack.append(Step(plate: current, selection: selection, name: step.name))
        return step
    }

    public mutating func redo(current: Plate, selection: UUID?) -> Step? {
        guard let step = redoStack.popLast() else { return nil }
        undoStack.append(Step(plate: current, selection: selection, name: step.name))
        return step
    }
}
