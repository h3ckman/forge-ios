// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import LiveActivityShared
import PrinterDoctor
import PrinterKit

/// Watches the app's printer and drives the system surfaces from it: notifications for what
/// happened, the Live Activity for where the print stands. A failed or cancelled print waits
/// a few seconds for the printer doctor's checks (forge D-50), so the notification and the
/// activity say why it stopped, not only that it did.
@MainActor
final class PrintMonitor {
    let activities: PrintActivityController
    /// Where notices go; the notifier by default, a recorder in tests.
    var deliver: (PrintNotice, UUID?) -> Void
    /// How long to wait for the doctor's findings after a job ends.
    var findingTimeout: Duration = .seconds(20)

    /// Whether Ready to Print is sent: it arrives with the rebuilt Settings (`OverhaulSwitch.rebuilt`).
    var sendsReadyToPrint: () -> Bool = { OverhaulSwitch.rebuilt.isOn }

    private var detector = PrintEventDetector()
    private var readiness = ReadyToPrintDetector()

    init(activities: PrintActivityController = PrintActivityController(),
         deliver: @escaping (PrintNotice, UUID?) -> Void = { PrintNotifier.shared.post($0, printerID: $1) }) {
        self.activities = activities
        self.deliver = deliver
    }

    func receive(_ snapshot: PrinterSnapshot, from store: PrinterStore) {
        let connected = store.link == .connected
        activities.update(snapshot: snapshot, connected: connected, printerName: store.printerName)
        for event in detector.receive(snapshot) { handle(event, from: store) }
        if readiness.receive(snapshot), sendsReadyToPrint() {
            deliver(.ready(printer: store.printerName), store.printerID)
        }
    }

    /// The link went down. The detector keeps its baseline, so a reconnect mid-print
    /// reports nothing twice.
    func lostConnection() {
        activities.lostConnection()
    }

    /// Another printer, or none: start again from the next snapshot.
    func reset() {
        detector = PrintEventDetector()
        readiness = ReadyToPrintDetector()
        activities.lostConnection()
    }

    private func handle(_ event: PrintEvent, from store: PrinterStore) {
        let printer = store.printerName, id = store.printerID
        switch event {
        case .failed, .cancelled:
            let ended = Date.now
            let doctor = store.doctor
            let canDiagnose = store.can(.logReading) || store.can(.jobHistory)
            let timeout = findingTimeout
            Task {
                let finding = canDiagnose ? await Self.finding(for: event, doctor: doctor, after: ended, timeout: timeout) : nil
                if let notice = PrintNotice(event, printer: printer, finding: finding) { deliver(notice, id) }
                activities.finish(message: finding)
            }
        default:
            if let notice = PrintNotice(event, printer: printer) { deliver(notice, id) }
        }
    }

    /// The doctor's account of how this job ended, once its checks after the end have run.
    static func finding(for event: PrintEvent, doctor: PrinterDoctorStore, after ended: Date, timeout: Duration) async -> String? {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if case .ready = doctor.phase, let diagnosis = doctor.diagnosis, diagnosis.generatedAt >= ended {
                return finding(for: event, in: diagnosis)
            }
            if case .failed = doctor.phase { return nil }
            try? await Task.sleep(for: .milliseconds(500))
        }
        return nil
    }

    /// The story of the job's end with the next step, when the logs say more than the
    /// printer's own message.
    static func finding(for event: PrintEvent, in diagnosis: Diagnosis) -> String? {
        guard let end = diagnosis.lastJob else { return nil }
        if let file = event.file, (file as NSString).lastPathComponent != (end.file as NSString).lastPathComponent { return nil }
        switch end.cause {
        case .unknown, .completed, .inProgress: return nil
        default: break
        }
        return [DoctorText.story(end), DoctorText.nextStep(end)].compactMap(\.self).joined(separator: " ")
    }
}
