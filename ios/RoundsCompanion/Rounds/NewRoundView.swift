import PhotosUI
import RoundsKit
import SwiftData
import SwiftUI
import UIKit

/// Set up a round: pick a saved course or read a scorecard photo (pars and
/// every set of tees), choose your tees, check the pars. The course is saved
/// for next time when the round starts.
struct NewRoundView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Course.updatedAt, order: .reverse) private var courses: [Course]
    let onStart: (Round) -> Void

    @State private var courseName = ""
    @State private var holeCount = 18
    @State private var pars: [Int] = Array(repeating: 4, count: 18)
    @State private var tees: [TeeSet] = []
    @State private var teeName = ""
    @State private var uncertainHoles: Set<Int> = []
    @State private var photoItem: PhotosPickerItem?
    @State private var isReading = false
    @State private var scan: AIResult?
    @State private var scanProblem: String?

    private var selectedTee: TeeSet? { tees.first { $0.name == teeName } }

    var body: some View {
        NavigationStack {
            Form {
                if !courses.isEmpty {
                    Section("Saved courses") {
                        ForEach(courses) { course in
                            Button {
                                load(course)
                            } label: {
                                HStack {
                                    Text(course.name)
                                    Spacer()
                                    Text("\(course.pars.count) holes · \(course.tees.count) tees")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Course") {
                    TextField("Course name", text: $courseName)
                        .textInputAutocapitalization(.words)
                }

                Section {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        HStack {
                            Label("Read pars and tees from a scorecard photo", systemImage: "camera.viewfinder")
                            if isReading {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isReading)

                    if let scan {
                        HStack {
                            Text(uncertainHoles.isEmpty
                                ? "Read \(holeCount) pars and \(tees.count) sets of tees. Check them below."
                                : "Read \(holeCount) pars and \(tees.count) sets of tees; check the highlighted holes.")
                            Spacer()
                            SourceBadge(source: scan.source, compact: true)
                        }
                        .font(.footnote)
                        Text("\(scan.latencyMilliseconds) ms · \(scan.modelVersion)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if let scanProblem {
                        Text(scanProblem).font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Scorecard")
                } footer: {
                    Text("Reading a photo needs signal: the on-device model handles text only, so photos go to Gemini in the cloud.")
                }

                if !tees.isEmpty {
                    Section("Your tees") {
                        Picker("Tees", selection: $teeName) {
                            ForEach(tees, id: \.name) { tee in
                                Text("\(tee.name) · \(tee.totalYards) y").tag(tee.name)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                }

                Section("Holes") {
                    Picker("Holes", selection: $holeCount) {
                        Text("9 holes").tag(9)
                        Text("18 holes").tag(18)
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    ForEach(0..<holeCount, id: \.self) { index in
                        Stepper(value: $pars[index], in: 3...6) {
                            HStack {
                                Text("Hole \(index + 1)")
                                if uncertainHoles.contains(index) {
                                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                                }
                                Spacer()
                                if let yards = yardage(ofHoleAt: index) {
                                    Text("\(yards) y").foregroundStyle(.secondary)
                                }
                                Text("Par \(pars[index])").foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Pars")
                } footer: {
                    Text("Total par \(pars.prefix(holeCount).reduce(0, +)).")
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await readScorecard(item) }
            }
            .navigationTitle("New round")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start() }
                }
            }
        }
    }

    private func yardage(ofHoleAt index: Int) -> Int? {
        guard let tee = selectedTee, tee.yards.indices.contains(index) else { return nil }
        return tee.yards[index]
    }

    private func load(_ course: Course) {
        courseName = course.name
        let count = course.pars.count == 9 ? 9 : 18
        holeCount = count
        var updated = Array(repeating: 4, count: 18)
        for (index, par) in course.pars.prefix(count).enumerated() { updated[index] = par }
        pars = updated
        tees = course.tees
        teeName = tees.first?.name ?? ""
        uncertainHoles = []
        scan = nil
        scanProblem = nil
    }

    private func start() {
        let trimmed = courseName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Unnamed course" : trimmed
        let roundPars = Array(pars.prefix(holeCount))

        // Save (or update) the course for next time.
        let usableTees = tees.filter { $0.yards.count == holeCount }
        if !trimmed.isEmpty {
            if let existing = courses.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
                existing.pars = roundPars
                if !usableTees.isEmpty { existing.tees = usableTees }
                existing.updatedAt = Date()
            } else {
                context.insert(Course(name: name, pars: roundPars, tees: usableTees))
            }
        }

        let round = Round(courseName: name, pars: roundPars)
        if let tee = selectedTee, tee.yards.count == holeCount {
            round.teeName = tee.name
            round.holeYards = tee.yards.map { $0 ?? 0 }
        }
        try? context.save()
        onStart(round)
        dismiss()
    }

    private func readScorecard(_ item: PhotosPickerItem) async {
        isReading = true
        scanProblem = nil
        scan = nil
        defer {
            isReading = false
            photoItem = nil
        }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data)
        else {
            scanProblem = "Couldn't open that photo."
            return
        }
        do {
            let answer = try await HybridText.preferOnDevice(
                image: Self.downscaled(image, maxSide: 1600),
                prompt: ScorecardReader.prompt
            )
            guard let card = ScorecardReader.read(from: answer.text) else {
                scan = nil
                scanProblem = "Couldn't read a 9- or 18-hole par row from that photo. Set the pars by hand."
                return
            }
            holeCount = card.pars.count
            var updated = pars
            var unsure: Set<Int> = []
            for (index, par) in card.pars.enumerated() {
                if let par {
                    updated[index] = par
                } else {
                    unsure.insert(index)
                }
            }
            pars = updated
            uncertainHoles = unsure
            tees = card.tees
            teeName = card.tees.first?.name ?? ""
            scan = answer
        } catch {
            scanProblem = "Couldn't read the photo. Photos go to the cloud model, so this needs signal. (\(ErrorText.brief(error)))"
        }
    }

    /// Phone photos are large; a smaller copy is plenty for reading a scorecard.
    private static func downscaled(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
