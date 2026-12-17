// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

/// The Printer tab: the chosen printer under its own hero, its live status, temperatures and
/// camera. The title menu switches printers; the Ender runs the scene's live print, which the
/// other tabs show in the accessory.
struct PrinterDashboardPage: View {
    let context: EntryContext
    let session: LivePrintSession
    @Binding var printerID: String
    @State private var openCamera: Samples.Camera?
    /// Whether the page's status line has scrolled under the bar, which then shows it as its subtitle.
    @State private var statusInBar = false
    @Environment(\.forgeMotion) private var motion
    @Namespace private var zoom

    private var printers: [Samples.Printer] { context.printers }
    private var printer: Samples.Printer? { printers.first { $0.id == printerID } ?? printers.first }

    var body: some View {
        NavigationStack {
            Group {
                if let printer {
                    if printer.isLiveSample {
                        Color.clear.livePrint(session) { print in
                            page(printer, status: DashboardStatus(print, context: context))
                        }
                    } else {
                        page(printer, status: DashboardStatus(printer, context: context))
                    }
                } else {
                    ContentUnavailableView {
                        Label(context.text("No Printers"), systemImage: "printer")
                    } description: {
                        Text(context.text("Add a printer to watch its prints here. Discover, Library and Create work without one."))
                    } actions: {
                        Button(context.text("Add Printer"), systemImage: "plus") {}.actionButton(.primary)
                    }
                    .navigationTitle(context.text("Printer"))
                }
            }
            .toolbarTitleDisplayMode(.inline)
            .toolbarTitleMenu { if printers.count > 1 { printerPicker } }
            .settingsButton(context)
        }
        .fullScreenCover(item: $openCamera) { camera in
            GlassMediaLiveView(context: context,
                               cameras: [camera] + context.glassMediaCameras.filter { $0.printer == camera.printer && $0.id != camera.id },
                               close: { openCamera = nil })
                .zoomTransition(from: camera.id, in: zoom)
        }
    }

    private var printerPicker: some View {
        Picker(selection: $printerID) {
            ForEach(printers) { printer in
                Label {
                    Text(context.text(printer.name))
                    Text(printer.badgeState.title)
                } icon: {
                    Image(systemName: Samples.touch(for: printer).symbol)
                }
                .tag(printer.id)
            }
        } label: {
            Text(context.text("Printer"))
        }
        .accessibilityIdentifier(context.id("printer-menu"))
    }

    private func page(_ printer: Samples.Printer, status: DashboardStatus) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
                IdentityHeroHeader(Samples.touch(for: printer)) {
                    VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                        Text(context.text(printer.name, long: "\(printer.name) in the workshop"))
                            .textRole(.title)
                            .font(.largeTitle.bold())
                        // The live status under the large title, on the page's own ground (UI-9).
                        // The bar sits over the hero's art, where a subtitle can't be read, so it
                        // takes the status only once this line has scrolled under it.
                        status.subtitle
                            .textRole(.body)
                            .font(.headline)
                            .contentTransition(.numericText())
                            .onGeometryChange(for: Bool.self) { proxy in
                                proxy.frame(in: .scrollView(axis: .vertical)).maxY < Tokens.Size.hitTarget * 2
                            } action: { under in
                                withAnimation(motion.resolve(.forge())) { statusInBar = under }
                            }
                            .accessibilityIdentifier(context.id("status"))
                        Text(context.text("\(printer.model) · \(printer.connector)"))
                            .textRole(.body)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                DashboardColumns {
                    hero(printer, status: status)
                } trailing: {
                    if !status.nozzleReadings.isEmpty { temperatures(status) }
                    camera(printer)
                }
                .padding(.horizontal, Tokens.Spacing.l)
                .padding(.bottom, Tokens.Spacing.xxxl * 2)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Backdrop.groupedBackground)
        .navigationTitle(context.text(printer.name))
        .toolbar {
            ToolbarItem(placement: .subtitle) {
                status.subtitle
                    .opacity(statusInBar ? 1 : 0)
                    .accessibilityHidden(!statusInBar)
            }
        }
        .sensoryFeedback(.selection, trigger: printer.id)
        .id(printer.id)
    }

    private func hero(_ printer: Samples.Printer, status: DashboardStatus) -> some View {
        StatusHero(state: status.state, title: Text(context.text(status.job ?? printer.name)),
                   subtitle: status.layer.map { Text(context.text("Layer \($0) of \(LivePrint.totalLayers)")) },
                   stateLabel: status.stateLabel, progress: status.progress, timeLeft: status.timeLeft,
                   message: status.message) {
            let nozzle = context.sceneDegrees(status.nozzle)
            let bed = context.sceneDegrees(status.bed)
            MetricChip(Text(context.text("Nozzle")), value: Text(nozzle.digits), unit: Text(nozzle.unit), systemImage: "flame.fill",
                       tint: HeatScale.color(at: status.nozzle / LivePrint.nozzleTarget), rolling: nozzle.number, gauge: {
                Gauge(value: min(status.nozzle, LivePrint.nozzleTarget), in: 0...LivePrint.nozzleTarget) { Text(context.text("Nozzle")) }
                    .tint(Gradient(colors: HeatScale.colors))
            })
            MetricChip(Text(context.text("Bed")), value: Text(bed.digits), unit: Text(bed.unit),
                       systemImage: "square.3.layers.3d.bottom.filled", tint: HeatScale.color(at: status.bed / LivePrint.bedTarget),
                       rolling: bed.number, gauge: {
                Gauge(value: min(status.bed, LivePrint.bedTarget), in: 0...LivePrint.bedTarget) { Text(context.text("Bed")) }
                    .tint(Gradient(colors: HeatScale.colors))
            })
            MetricChip(Text(context.text("Speed")), value: Text(context.scenePercent(status.speed)), systemImage: "speedometer",
                       rolling: status.speed)
            MetricChip(Text(context.text("Fan")), value: Text(context.scenePercent(status.fan)), systemImage: "fan.fill",
                       tint: Color(Tokens.Color.Data.series2), rolling: status.fan, dial: {
                Gauge(value: status.fan) { Text(context.text("Fan")) } currentValueLabel: { Text(context.scenePercent(status.fan)) }
                    .tint(Color(Tokens.Color.Data.series2))
            })
        } actions: {
            actions(printer, status: status)
        }
        .accessibilityIdentifier(context.id("hero"))
    }

    @ViewBuilder private func actions(_ printer: Samples.Printer, status: DashboardStatus) -> some View {
        let live = status.live
        switch status.state {
        case .printing, .heating:
            if status.state == .printing {
                Button(context.text("Pause"), systemImage: "pause.fill") { if let live { session.pause(live) } }
                    .actionButton(.primary)
                    .accessibilityIdentifier(context.id("pause"))
            }
            stopButton(live)
        case .paused:
            Button(context.text("Resume"), systemImage: "play.fill") { if let live { session.resume(live) } }
                .actionButton(.primary)
                .accessibilityIdentifier(context.id("resume"))
            stopButton(live)
        case .done:
            Button(context.text("Print Again"), systemImage: "arrow.clockwise") { if let live { session.restart(live) } }
                .actionButton(.primary)
                .accessibilityIdentifier(context.id("print-again"))
        case .idle:
            if live != nil {
                Button(context.text("Print Again"), systemImage: "arrow.clockwise") { if let live { session.restart(live) } }
                    .actionButton(.primary)
                    .accessibilityIdentifier(context.id("print-again"))
            } else {
                Button(context.text("Choose a Model"), systemImage: "cube") {}.actionButton(.primary)
            }
        case .offline, .error:
            Button(context.text("Try Again"), systemImage: "arrow.clockwise") {}.actionButton(.secondary)
        }
    }

    private func stopButton(_ live: LivePrint?) -> some View {
        StopPrintButton(context: context) { if let live { session.stop(live) } }
    }

    private func temperatures(_ status: DashboardStatus) -> some View {
        GroupBox {
            TemperatureChart([
                TemperatureSeries(id: "nozzle", name: Text(context.text("Nozzle")), readings: status.nozzleReadings,
                                  target: status.nozzleTarget.map { context.sceneDegrees($0).number },
                                  color: HeatScale.color(at: 1), value: Text(context.temperature(status.nozzle)),
                                  targetLabel: status.nozzleTarget.map { Text(context.text("Target \(context.temperature($0))")) }),
                TemperatureSeries(id: "bed", name: Text(context.text("Bed")), readings: status.bedReadings,
                                  target: status.bedTarget.map { context.sceneDegrees($0).number },
                                  color: HeatScale.color(at: 0.66), value: Text(context.temperature(status.bed)),
                                  targetLabel: status.bedTarget.map { Text(context.text("Target \(context.temperature($0))")) }),
            ])
        } label: {
            Label(context.text("Temperatures · Last Minute"), systemImage: "thermometer.medium")
        }
        .groupBoxStyle(.card())
        .accessibilityIdentifier(context.id("temperatures"))
    }

    @ViewBuilder private func camera(_ printer: Samples.Printer) -> some View {
        if let camera = context.glassMediaCameras.first(where: { $0.printer == printer.name }) {
            Button { openCamera = camera } label: {
                CameraTile(name: Text(context.text(camera.name)), source: camera.source, state: camera.state,
                           age: camera.stillAge.map(context.glassMediaAge)) {
                    camera.feed
                }
            }
            .buttonStyle(.plain)
            .zoomSource(id: camera.id, in: zoom)
            .accessibilityHint(Text(context.text("Opens the live view.")))
            .accessibilityIdentifier(context.id("camera"))
        }
    }
}

/// Stop Print, which asks first in a confirmation dialog anchored to it (UI-21, SWIFTUI-56): the
/// same for a tap, VoiceOver and Switch Control.
private struct StopPrintButton: View {
    let context: EntryContext
    let stop: () -> Void
    @State private var confirmsStop = false

    var body: some View {
        Button(context.text("Stop Print"), systemImage: "stop.fill", role: .destructive) { confirmsStop = true }
            .actionButton(.secondary)
            .confirmationDialog(Text(context.text("Stop the print?")), isPresented: $confirmsStop, titleVisibility: .visible) {
                Button(context.text("Stop Print"), role: .destructive, action: stop)
            } message: {
                Text(context.text("The part on the bed can't be finished."))
            }
            .accessibilityIdentifier(context.id("stop"))
    }
}

/// The dashboard's two columns: one above the other in a compact window or at accessibility
/// sizes; side by side, the hero leading, in a regular one. `AnyLayout` switches between them
/// without rebuilding the columns, so the camera and the chart keep running through a resize.
private struct DashboardColumns<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = sizeClass == .regular && !typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .top, spacing: Tokens.Spacing.l))
            : AnyLayout(VStackLayout(spacing: Tokens.Spacing.l))
        layout {
            VStack(spacing: Tokens.Spacing.l) { leading }.frame(maxWidth: .infinity)
            VStack(spacing: Tokens.Spacing.l) { trailing }.frame(maxWidth: .infinity)
        }
    }
}

/// What the dashboard shows of a printer: the live print's values for the Ender, or a sample
/// printer's own.
struct DashboardStatus {
    var live: LivePrint?
    var state: PrinterStateBadge.State
    var stateLabel: Text?
    var job: String?
    var progress: Double?
    var layer: Int?
    var minutesLeft: Int?
    var nozzle: Double
    var bed: Double
    var nozzleTarget: Double?
    var bedTarget: Double?
    var fan: Double
    var speed: Double
    /// Readings in the unit shown, for the chart.
    var nozzleReadings: [Double]
    var bedReadings: [Double]
    var timeLeft: Text?
    var message: Text?
    var subtitle: Text

    init(_ print: LivePrint, context: EntryContext) {
        live = print
        state = print.isStopped ? .idle : print.isDone ? .done : print.isPaused ? .paused : .printing
        stateLabel = print.isStopped ? Text(context.text("Stopped")) : nil
        job = "tower.3mf"
        progress = print.isStopped ? nil : print.progress
        layer = print.isStopped ? nil : print.layer
        minutesLeft = print.minutesLeft
        nozzle = print.nozzle
        bed = print.bed
        nozzleTarget = print.nozzleTargetNow
        bedTarget = print.bedTargetNow
        fan = print.fan
        speed = print.isPaused || print.isDone || print.isStopped ? 0 : 1
        nozzleReadings = print.readings(of: \.nozzle).map { context.sceneDegrees($0).number }
        bedReadings = print.readings(of: \.bed).map { context.sceneDegrees($0).number }
        let percent = context.scenePercent(print.progress)
        if print.isStopped {
            message = Text(context.text("You stopped the print. The part on the bed can't be finished; the heaters are cooling."))
            subtitle = Text(context.text("Stopped"))
        } else if print.isDone {
            timeLeft = Text(context.text("Finished just now"))
            subtitle = Text(context.text("Finished"))
        } else {
            timeLeft = Text(context.text("\(context.sceneDuration(minutes: print.minutesLeft)) left"))
            subtitle = Text(context.text(print.isPaused ? "Paused · \(percent)" : "Printing · \(percent)"))
        }
    }

    init(_ printer: Samples.Printer, context: EntryContext) {
        state = printer.badgeState
        job = printer.job
        let running = [.printing, .paused].contains(printer.state)
        progress = running ? printer.progress : nil
        layer = running ? max(1, Int(printer.progress * Double(LivePrint.totalLayers))) : nil
        minutesLeft = printer.minutesLeft
        nozzle = Double(printer.nozzle)
        bed = Double(printer.bed)
        switch printer.state {
        case .heating:
            nozzleTarget = 240
            bedTarget = 100
        case .printing, .paused:
            nozzleTarget = Double(printer.nozzle)
            bedTarget = Double(printer.bed)
        default:
            break
        }
        fan = printer.state == .printing ? 0.8 : 0
        speed = printer.state == .printing ? 1 : 0
        let heating = printer.state == .heating
        let samples = printer.state == .offline ? 0 : 60
        func readings(_ now: Double, from start: Double) -> [Double] {
            (0..<samples).map { index in
                let t = Double(index)
                let value = heating ? start + (now - start) * t / 59 : now + 0.6 * sin(t * 0.8)
                return context.sceneDegrees(value).number
            }
        }
        nozzleReadings = readings(nozzle, from: 24)
        bedReadings = readings(bed, from: 23)
        if let minutes = printer.minutesLeft {
            timeLeft = Text(context.text("\(context.sceneDuration(minutes: minutes)) left"))
        }
        switch printer.state {
        case .offline:
            message = Text(context.text("Not seen since this morning. Check that it's on and on the same network."))
            subtitle = Text(printer.badgeState.title)
        case .printing, .paused:
            subtitle = Text("\(printer.badgeState.title) · \(context.scenePercent(printer.progress))")
        default:
            subtitle = Text(printer.badgeState.title)
        }
    }
}

extension Samples.Printer {
    /// The printer the scenes' live print runs on.
    var isLiveSample: Bool { id == "ender" && state == .printing }
}
