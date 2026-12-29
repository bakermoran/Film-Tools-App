import SwiftUI

struct MeterView: View {
    @Environment(\.openURL) private var openURL
    @AppStorage(StorageKey.iso) private var iso = 400
    @AppStorage(StorageKey.meteredInput) private var reciprocityInput = ""
    @AppStorage(StorageKey.selectedTab) private var tab = AppTab.reciprocity
    @AppStorage(StorageKey.filters) private var filters = FilterStack()
    @AppStorage(StorageKey.flashSync) private var flashSync = 125
    @AppStorage(StorageKey.flashMetered) private var flashMeteredThirds = 21
    @AppStorage("meter.mode") private var mode = MeterMode.spot
    @AppStorage("meter.priority") private var priority = MeterPriority.aperture
    @AppStorage("meter.aperture") private var apertureThirds = 18
    @AppStorage("meter.shutter") private var shutterThirds = 21
    /// In thirds of a stop.
    @AppStorage("meter.calibration.spot") private var spotCalibration = 0
    @AppStorage("meter.calibration.incident") private var incidentCalibration = 0

    @State private var camera = LightMeterCamera()
    @State private var held: MeterReading?
    @State private var holdCountdown: Int?
    @State private var holdTask: Task<Void, Never>?
    @State private var spot: CGPoint?
    @State private var zoom = 1.0
    @State private var showingCalibration = false

    private var calibration: Double { Double(mode == .spot ? spotCalibration : incidentCalibration) / 3 }
    private var reading: MeterReading? { held ?? camera.reading }
    private var ev100: Double? { reading.map { $0.ev100 + calibration } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                        .listRowInsets(EdgeInsets())
                } footer: {
                    SectionNote {
                        Text(mode == .spot
                             ? "Tap to meter a different spot. The phone meters a small area around the circle. Zoom in to narrow it."
                             : "Cover the front camera with a white diffuser, like paper or half a ping-pong ball. Hold the phone at your subject with the screen facing where you'll shoot from, then tap Hold.")
                    }
                }

                notesSection
                settingsSection
                if let ev100 {
                    TitledSection(filters.isEmpty
                            ? "Equivalent exposures at ISO \(iso)"
                            : "Equivalent exposures at ISO \(iso) with filters") {
                        PairsTable(ev: LightMeter.ev(ev100, iso: Double(iso)) - filters.stops,
                                   highlight: priority == .aperture ? apertureThirds : nil)
                    }
                }
            }
            .groundBackground()
            .navigationTitle("Meter")
            .safeAreaInset(edge: .bottom) {
                Picker("Mode", selection: $mode) {
                    ForEach(MeterMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(6)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .toolbar {
                FilmToolbarItem()
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingCalibration = true } label: {
                        Label("Calibrate", systemImage: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showingCalibration) {
                MeterCalibrationView(mode: mode, camera: camera,
                                     spot: $spotCalibration, incident: $incidentCalibration)
            }
            .task(id: mode) {
                spot = nil
                zoom = 1
                await camera.start(mode.cameraPosition)
            }
            .onDisappear {
                handOff()
                cancelHoldCountdown()
                camera.stop()
            }
            .onChange(of: mode) {
                cancelHoldCountdown()
                held = nil
            }
            .sensoryFeedback(.success, trigger: held) { old, new in old == nil && new != nil }
        }
    }

    @ViewBuilder private var preview: some View {
        switch camera.status {
        case .denied:
            ContentUnavailableView {
                Label("Camera access is off", systemImage: "camera")
            } description: {
                Text("The meter reads light through the camera. Turn on camera access in Settings.")
            } actions: {
                Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            }
        case .unavailable:
            ContentUnavailableView("No camera", systemImage: "camera",
                                   description: Text("This device doesn't have a camera the meter can use."))
        case .idle, .starting, .running:
            GeometryReader { geo in
                ZStack {
                    CameraPreview(session: camera.session, device: camera.device) { viewPoint, devicePoint in
                        guard mode == .spot else { return }
                        spot = viewPoint
                        camera.meter(at: devicePoint)
                    }
                    if mode == .spot {
                        Reticle()
                            .position(spot ?? CGPoint(x: geo.size.width / 2, y: geo.size.height / 2))
                            .allowsHitTesting(false)
                    }
                    if let holdCountdown {
                        Text(verbatim: "\(holdCountdown)")
                            .font(.system(size: 96, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .shadow(radius: 8)
                            .allowsHitTesting(false)
                    }
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
                    // View coordinates no longer line up after a resize, so go back to the center.
                    guard spot != nil else { return }
                    spot = nil
                    camera.meter(at: CGPoint(x: 0.5, y: 0.5))
                }
            }
            .frame(height: 380)
            .background(.black)
            .overlay(alignment: .top) { readingCard }
            .overlay(alignment: .bottom) { previewControls }
            .environment(\.colorScheme, .dark)
        }
    }

    private var readingCard: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                if let result {
                    Text(result.value)
                        .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(result.warnings.isEmpty ? Color.primary : .caution)
                        .contentTransition(.numericText())
                        .animation(.default, value: result.value)
                    Text(result.detail)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Color.secondaryText)
                } else {
                    Text(camera.status == .running ? "Reading…" : "Starting the camera…")
                        .font(.headline)
                        .foregroundStyle(Color.secondaryText)
                }
            }
            Spacer(minLength: 0)
            if held != nil {
                Image(systemName: "lock.fill")
                    .font(.headline)
                    .foregroundStyle(.yellow)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .padding(12)
        .allowsHitTesting(false)
    }

    private var previewControls: some View {
        HStack {
            if mode == .spot {
                HStack(spacing: 4) {
                    ForEach(LightMeterCamera.zoomLevels, id: \.self) { level in
                        Button(level.formattedDecimal() + "×") {
                            zoom = level
                            camera.setZoom(level)
                        }
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .frame(width: 36, height: 36)
                        .background(zoom == level ? AnyShapeStyle(.yellow.opacity(0.9)) : AnyShapeStyle(.ultraThinMaterial),
                                    in: Circle())
                        .foregroundStyle(zoom == level ? .black : .primary)
                    }
                }
            }
            Spacer()
            Button(action: toggleHold) {
                Label(holdLabel, systemImage: held == nil ? "lock.open" : "lock.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(held == nil ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.yellow.opacity(0.9)),
                                in: Capsule())
                    .foregroundStyle(held == nil ? .primary : Color.black)
            }
            .disabled(held == nil && camera.reading == nil)
        }
        .buttonStyle(.plain)
        .padding(12)
    }

    private var holdLabel: LocalizedStringKey {
        if held != nil { return "Release" }
        if holdCountdown != nil { return "Cancel" }
        return mode == .incident ? "Hold in 3 s" : "Hold"
    }

    /// Spot holds right away. Incident waits three seconds, since the screen faces away from you
    /// while you take the reading, and buzzes when it locks.
    private func toggleHold() {
        if held != nil {
            held = nil
        } else if holdCountdown != nil {
            cancelHoldCountdown()
        } else if mode == .spot {
            held = camera.reading
        } else {
            holdTask = Task {
                for second in [3, 2, 1] {
                    holdCountdown = second
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                }
                holdCountdown = nil
                held = camera.reading
            }
        }
    }

    /// Prefills the other tabs with the current reading when you switch away, so the
    /// Reciprocity tab starts at the metered time and the Flash tab at the metered aperture.
    private func handOff() {
        guard let ev100 else { return }
        let unfiltered = LightMeter.ev(ev100, iso: Double(iso))

        // The Reciprocity tab adds the filters itself, so it gets the time without them.
        let seconds = switch priority {
        case .aperture: LightMeter.seconds(ev: unfiltered, fNumber: Aperture.fNumber(apertureThirds))
        case .shutter: Shutter.seconds(shutterThirds) / pow(2, filters.stops)
        }
        if seconds.isFinite, seconds > 0 {
            reciprocityInput = MeterFormat.reciprocityInput(seconds)
        }

        // Flash power doesn't account for ND, so the Flash tab gets the aperture without filters,
        // metered at its sync speed.
        let sync = 1 / Double(flashSync)
        let thirds = Aperture.nearest(to: LightMeter.fNumber(ev: unfiltered, seconds: sync))
        flashMeteredThirds = min(max(thirds, Aperture.widest), Aperture.narrowest)
    }

    private func cancelHoldCountdown() {
        holdTask?.cancel()
        holdTask = nil
        holdCountdown = nil
    }

    private struct Result {
        var value: String
        var detail: String
        /// The metered time without filters, set when the time through them is 1 s or longer.
        /// The Reciprocity tab adds the filters itself.
        var longExposure: Double?
        var warnings: [LocalizedStringKey]
    }

    private var result: Result? {
        guard let ev100, let reading else { return nil }
        let unfiltered = LightMeter.ev(ev100, iso: Double(iso))
        let ev = unfiltered - filters.stops
        let filterNote = filters.isEmpty ? "" : " · " + FilterStack.stopsLabel(filters.stops)
        var warnings: [LocalizedStringKey] = []
        var result: Result

        switch priority {
        case .aperture:
            let fNumber = Aperture.fNumber(apertureThirds)
            let seconds = LightMeter.seconds(ev: ev, fNumber: fNumber)
            result = Result(value: MeterFormat.shutter(seconds),
                            detail: String(localized: "\(Aperture.label(apertureThirds)) · ISO \(iso) · \(MeterFormat.ev(ev100))") + filterNote,
                            longExposure: seconds >= 1 ? LightMeter.seconds(ev: unfiltered, fNumber: fNumber) : nil,
                            warnings: [])
            if seconds < Shutter.seconds(Shutter.fastest) * 0.9 {
                warnings.append("Faster than 1/8000. Most cameras don't go this fast.")
            }
        case .shutter:
            let thirds = Aperture.nearest(to: LightMeter.fNumber(ev: ev, seconds: Shutter.seconds(shutterThirds)))
            result = Result(value: Aperture.label(thirds),
                            detail: String(localized: "\(Shutter.label(shutterThirds)) · ISO \(iso) · \(MeterFormat.ev(ev100))") + filterNote,
                            longExposure: nil, warnings: [])
            if thirds < Aperture.widest {
                warnings.append("Wider than most lenses open.")
            } else if thirds > Aperture.narrowest {
                warnings.append("Smaller than most lenses stop down.")
            }
        }

        switch reading.quality {
        case .good: break
        case .estimate:
            warnings.append("This is at the edge of what the camera can measure. The reading is an estimate.")
        case .tooDark:
            warnings.append("Too dark for the camera to measure. The light is \(MeterFormat.ev(ev100)) or darker. The exposure needs to be at least this long.")
        case .tooBright:
            warnings.append("Too bright for the camera to measure. The light is \(MeterFormat.ev(ev100)) or brighter.")
        }
        result.warnings = warnings
        return result
    }

    @ViewBuilder private var notesSection: some View {
        if let result, !result.warnings.isEmpty || result.longExposure != nil {
            Section {
                ForEach(result.warnings.indices, id: \.self) { WarningLabel(result.warnings[$0]) }
                if let seconds = result.longExposure {
                    Button {
                        reciprocityInput = MeterFormat.reciprocityInput(seconds)
                        tab = .reciprocity
                    } label: {
                        Label("Correct for reciprocity failure", systemImage: "hourglass")
                    }
                }
            }
        }
    }

    private var settingsSection: some View {
        TitledSection("Exposure") {
            FilmISOPicker()
            FiltersRow(filters: $filters)
            Picker("Priority", selection: $priority) {
                ForEach(MeterPriority.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            switch priority {
            case .aperture:
                Picker("Aperture", selection: $apertureThirds) {
                    ForEach(Aperture.choices, id: \.self) { Text(Aperture.label($0)).tag($0) }
                }
            case .shutter:
                Picker("Shutter", selection: $shutterThirds) {
                    ForEach(Shutter.choices.reversed(), id: \.self) { Text(Shutter.label($0)).tag($0) }
                }
            }
        }
    }
}

private struct Reticle: View {
    var body: some View {
        ZStack {
            Circle().stroke(.yellow, lineWidth: 2)
            Circle().fill(.yellow).frame(width: 4, height: 4)
        }
        .frame(width: 44, height: 44)
        .shadow(color: .black.opacity(0.5), radius: 2)
    }
}

private struct PairsTable: View {
    let ev: Double
    let highlight: Int?

    var body: some View {
        Grid(horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text("Aperture").tableCell(.leading); Text("Shutter").tableCell()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.secondaryText)
            ForEach(LightMeter.pairApertures, id: \.self) { thirds in
                let seconds = LightMeter.seconds(ev: ev, fNumber: Aperture.fNumber(thirds))
                let tooFast = seconds < Shutter.seconds(Shutter.fastest) * 0.9
                TableDivider()
                GridRow {
                    Text(Aperture.label(thirds)).tableCell(.leading)
                    Text(MeterFormat.shutter(seconds))
                        .foregroundStyle(tooFast ? Color.caution : .primary)
                        .tableCell()
                }
                .font(.subheadline.monospacedDigit())
                .fontWeight(thirds == highlight ? .semibold : .regular)
                .foregroundStyle(thirds == highlight ? Color.accentColor : .primary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct MeterCalibrationView: View {
    let mode: MeterMode
    let camera: LightMeterCamera
    @Binding var spot: Int
    @Binding var incident: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let reading = camera.reading {
                        let offset = Double(mode == .spot ? spot : incident) / 3
                        LabeledContent("\(Text(mode.label)) reads now", value: MeterFormat.ev(reading.ev100 + offset))
                            .monospacedDigit()
                    }
                } footer: {
                    SectionNote {
                        Text("Calibration matches this phone to a handheld meter. Both meter the same evenly lit surface, and the offset makes the readings agree. EV here is at ISO 100.")
                    }
                }
                Section {
                    stepper("Spot", value: $spot)
                } footer: {
                    SectionNote {
                        Text("If the phone reads EV 12 and your meter reads EV 11⅔, the offset is −⅓.")
                    }
                }
                Section {
                    stepper("Incident", value: $incident)
                } footer: {
                    SectionNote {
                        Text("Each diffuser passes a different amount of light. A calibration only applies to the diffuser it was made with.")
                    }
                }
                Section {
                    Button("Reset", role: .destructive) {
                        spot = 0
                        incident = 0
                    }
                }
            }
            .groundBackground()
            .navigationTitle("Calibration")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func stepper(_ title: LocalizedStringKey, value: Binding<Int>) -> some View {
        Stepper(value: value, in: -9...9) {
            LabeledContent(title, value: value.wrappedValue == 0
                           ? String(localized: "None")
                           : String(localized: "\(MeterFormat.thirds(Double(value.wrappedValue) / 3, signed: true)) EV"))
                .monospacedDigit()
        }
    }
}

#Preview {
    MeterView()
        .environment(FilmStore())
}
