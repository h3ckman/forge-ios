// SPDX-License-Identifier: AGPL-3.0-only
import ActivityKit
import Foundation
import LiveActivityShared
import PrinterKit

/// Where push tokens would go, if the person opts in to remote updates (forge D-13, D-24).
/// With a relay, the activity is requested with `pushType: .token`, and its update token and
/// the app's push-to-start token are handed over as they change; a hub or relay can then
/// push `PrintActivityState` JSON as the `content-state` (spec/print-activity-state.schema.json)
/// when the app isn't running. Nothing implements it yet; without one, updates are local.
protocol PrintActivityPushRelay: Sendable {
    /// The token that updates or ends this print's activity. Arrives again whenever it changes.
    func register(updateToken: Data, activityID: String, info: PrintActivityInfo) async
    /// The token that starts a print activity remotely (push-to-start).
    func register(pushToStartToken: Data) async
}

/// Runs the print Live Activity from the printer's snapshots: starts it when a job is
/// active, updates it when something noticeable changes, ends it with the final state.
@MainActor
final class PrintActivityController {
    /// Set when the person opts in to remote updates; nil keeps everything on the device.
    var relay: (any PrintActivityPushRelay)? {
        didSet { host.relay = relay }
    }

    /// The printer's look for a new activity, by the printer's name, and whether the rebuilt
    /// design draws it (`OverhaulSwitch.rebuilt`). Both are fixed for the activity's life.
    typealias Appearance = @MainActor (_ printerName: String) -> (look: PrintActivityLook?, usesKitLook: Bool)

    /// The defaults key for Settings › Notifications › Live Activity; missing means on.
    static let settingKey = "notifications.liveActivity"

    private let host: any PrintActivityHost
    private let appearance: Appearance
    private let defaults: UserDefaults
    private var current: (id: String, info: PrintActivityInfo)?
    private var lastState: PrintActivityState?

    init(host: any PrintActivityHost = SystemActivityHost(), appearance: @escaping Appearance = PrintActivityController.savedAppearance,
         defaults: UserDefaults = .standard) {
        self.host = host
        self.appearance = appearance
        self.defaults = defaults
    }

    /// Whether the person wants a new print on the Lock Screen and in the Dynamic Island.
    var isSwitchedOn: Bool { defaults.object(forKey: Self.settingKey) as? Bool ?? true }

    /// The selected printer's look, when it's the printer the activity follows, and the switch.
    static func savedAppearance(printerName: String) -> (look: PrintActivityLook?, usesKitLook: Bool) {
        let record = PrinterLibrary.shared.selected.flatMap { $0.name == printerName ? $0 : nil }
        return (record.map { PrintActivityLook($0.touch) }, OverhaulSwitch.rebuilt.isOn)
    }

    /// Follows the printer. `connected` is false while the link is down: the activity then
    /// shows "Not connected" with the last values.
    func update(snapshot: PrinterSnapshot, connected: Bool, printerName: String, now: Date = .now) {
        let job = snapshot.job
        if let current, connected, snapshot.hasActiveJob, let file = job?.file,
           current.info != PrintActivityInfo(printerName: printerName, file: file) {
            // Another printer or another job: this one is over.
            end(state: lastState.map { var s = $0; s.phase = .offline; return s }, immediately: true)
        }
        guard let state = Self.state(snapshot: snapshot, connected: connected, now: now) else { return }
        guard current != nil else {
            guard snapshot.hasActiveJob, connected, let file = job?.file else { return }
            start(PrintActivityInfo(printerName: printerName, file: file), state: state, now: now)
            return
        }
        if state.phase == .finished {
            lastState = state
            finish()
        } else if lastState.map(state.differsNoticeably(from:)) ?? true {
            // A failed or cancelled print waits here for the printer doctor's finding; the
            // monitor then calls `finish(message:)`.
            show(state, now: now)
        }
    }

    /// The link to the printer dropped: keep the activity, marked offline.
    func lostConnection() {
        guard current != nil, var state = lastState, !state.phase.isFinal, state.phase != .offline else { return }
        state.phase = .offline
        show(state, now: .now)
    }

    /// Ends the activity with the last state; `message` is the printer doctor's finding.
    func finish(message: String? = nil) {
        guard current != nil, var state = lastState else { return }
        if let message { state.message = message }
        end(state: state, immediately: false)
    }

    /// True while an activity is showing.
    var isActive: Bool { current != nil }

    /// The last state shown.
    var currentState: PrintActivityState? { lastState }

    // MARK: State

    /// The activity's state for a snapshot; nil when there's no job to show.
    nonisolated static func state(snapshot: PrinterSnapshot, connected: Bool, now: Date) -> PrintActivityState? {
        guard let job = snapshot.job else { return nil }
        let phase: PrintActivityState.Phase
        switch job.state {
        case .printing: phase = .printing
        case .paused: phase = .paused
        case .complete: phase = .finished
        case .cancelled: phase = .cancelled
        case .error: phase = .failed
        case .idle, .other: return nil
        }
        let left = PrinterStore.timeLeft(in: snapshot)
        func temperature(_ role: HeaterRole) -> PrintActivityState.Temperature? {
            guard let heater = snapshot.heater(role: role), let actual = heater.actual else { return nil }
            return .init(actual: actual, target: heater.target)
        }
        return PrintActivityState(
            phase: connected ? phase : .offline,
            progress: snapshot.progress,
            layer: job.layer,
            layerCount: job.layerCount,
            endsAt: phase == .printing ? left.map { now.addingTimeInterval($0.seconds).timeIntervalSince1970 } : nil,
            endIsEstimate: left?.isEstimate ?? false,
            nozzle: temperature(.nozzle(0)),
            bed: temperature(.bed),
            message: phase == .printing ? nil : job.message ?? snapshot.firmware.message
        )
    }

    /// A printing activity goes stale a quarter of an hour after its end time with no word
    /// since: the system then dims it rather than show a countdown that ran out.
    nonisolated static func staleDate(_ state: PrintActivityState, now: Date) -> Date? {
        guard state.phase == .printing else { return nil }
        return (state.endDate ?? now).addingTimeInterval(15 * 60)
    }

    // MARK: Host

    private func start(_ info: PrintActivityInfo, state: PrintActivityState, now: Date) {
        // An activity from before a relaunch carries on rather than starting a second one.
        if let id = host.existing(info) {
            current = (id, info)
            show(state, now: now)
            return
        }
        // Switched off in Settings: no new activity. One already running still ends as usual.
        guard isSwitchedOn else { return }
        let (look, usesKitLook) = appearance(info.printerName)
        let attributes = PrintActivityAttributes(info: info, look: look, usesKitLook: usesKitLook)
        guard host.isEnabled, let id = host.request(attributes, state: state, staleDate: Self.staleDate(state, now: now)) else { return }
        current = (id, info)
        lastState = state
    }

    private func show(_ state: PrintActivityState, now: Date) {
        guard let current else { return }
        lastState = state
        host.update(current.id, state: state, staleDate: Self.staleDate(state, now: now))
    }

    private func end(state: PrintActivityState?, immediately: Bool) {
        guard let current else { return }
        self.current = nil
        lastState = state
        // A finished or failed print stays on the Lock Screen for an hour, then goes.
        host.end(current.id, state: state, dismissAfter: immediately ? nil : .now.addingTimeInterval(60 * 60))
    }
}

/// What the controller needs from ActivityKit, so its logic can be tested without it.
@MainActor
protocol PrintActivityHost: AnyObject {
    var relay: (any PrintActivityPushRelay)? { get set }
    var isEnabled: Bool { get }
    /// A running activity for this print (from before a relaunch), by id.
    func existing(_ info: PrintActivityInfo) -> String?
    /// Starts an activity; its id, or nil if the system refused.
    func request(_ info: PrintActivityInfo, state: PrintActivityState, staleDate: Date?) -> String?
    /// Starts an activity with the printer's look and the design that draws it.
    func request(_ attributes: PrintActivityAttributes, state: PrintActivityState, staleDate: Date?) -> String?
    func update(_ id: String, state: PrintActivityState, staleDate: Date?)
    /// Ends it; `dismissAfter` nil takes it away now.
    func end(_ id: String, state: PrintActivityState?, dismissAfter: Date?)
}

extension PrintActivityHost {
    /// A host that only records requests takes the print's info alone.
    func request(_ attributes: PrintActivityAttributes, state: PrintActivityState, staleDate: Date?) -> String? {
        request(attributes.info, state: state, staleDate: staleDate)
    }
}

/// ActivityKit itself. Calls run one after another, in the order made, and find the
/// activity by id each time (an `Activity` can't cross into the tasks).
@MainActor
final class SystemActivityHost: PrintActivityHost {
    var relay: (any PrintActivityPushRelay)? {
        didSet { watchPushToStart() }
    }

    private var queue: Task<Void, Never>?
    private var tokenTasks: [String: Task<Void, Never>] = [:]
    private var pushToStartTask: Task<Void, Never>?

    var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    func existing(_ info: PrintActivityInfo) -> String? {
        Activity<PrintActivityAttributes>.activities.first { $0.attributes.info == info && $0.activityState == .active }?.id
    }

    func request(_ info: PrintActivityInfo, state: PrintActivityState, staleDate: Date?) -> String? {
        request(PrintActivityAttributes(info: info), state: state, staleDate: staleDate)
    }

    func request(_ attributes: PrintActivityAttributes, state: PrintActivityState, staleDate: Date?) -> String? {
        let info = attributes.info
        do {
            let activity = try Activity.request(attributes: attributes,
                                                content: ActivityContent(state: state, staleDate: staleDate),
                                                pushType: relay == nil ? nil : .token)
            let id = activity.id
            if let relay { tokenTasks[id] = Task { await Self.forwardTokens(of: id, info: info, to: relay) } }
            return id
        } catch {
            return nil
        }
    }

    func update(_ id: String, state: PrintActivityState, staleDate: Date?) {
        let content = ActivityContent(state: state, staleDate: staleDate)
        enqueue { await Self.activity(id)?.update(content) }
    }

    func end(_ id: String, state: PrintActivityState?, dismissAfter: Date?) {
        tokenTasks.removeValue(forKey: id)?.cancel()
        let content = state.map { ActivityContent(state: $0, staleDate: nil) }
        let policy: ActivityUIDismissalPolicy = dismissAfter.map { .after($0) } ?? .immediate
        enqueue { await Self.activity(id)?.end(content, dismissalPolicy: policy) }
    }

    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        let previous = queue
        queue = Task {
            await previous?.value
            await work()
        }
    }

    nonisolated private static func activity(_ id: String) -> Activity<PrintActivityAttributes>? {
        Activity<PrintActivityAttributes>.activities.first { $0.id == id }
    }

    nonisolated private static func forwardTokens(of id: String, info: PrintActivityInfo, to relay: any PrintActivityPushRelay) async {
        guard let activity = activity(id) else { return }
        for await token in activity.pushTokenUpdates {
            await relay.register(updateToken: token, activityID: id, info: info)
        }
    }

    private func watchPushToStart() {
        pushToStartTask?.cancel()
        guard let relay else { return }
        pushToStartTask = Task {
            for await token in Activity<PrintActivityAttributes>.pushToStartTokenUpdates {
                await relay.register(pushToStartToken: token)
            }
        }
    }
}
