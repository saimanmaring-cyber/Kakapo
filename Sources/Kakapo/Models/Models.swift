import Foundation
import AppKit
import AVFoundation
import SwiftUI
import Observation
import os

enum TimerState: Equatable {
    case idle
    case running
    case paused
    case completed
}

enum PopoverTab: String, CaseIterable, Identifiable {
    case timer = "Timer"
    case history = "History"
    var id: String { rawValue }
}

enum HistoryPeriod: String, CaseIterable, Identifiable {
    case today = "Today"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case yearly = "Yearly"
    var id: String { rawValue }
}

struct StudySession: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date
    let plannedSeconds: Int
    let durationSeconds: Int
    let taskName: String
    let tag: String

    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        plannedSeconds: Int,
        durationSeconds: Int,
        taskName: String,
        tag: String = ""
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedSeconds = plannedSeconds
        self.durationSeconds = durationSeconds
        self.taskName = taskName
        self.tag = tag
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        endedAt = try c.decode(Date.self, forKey: .endedAt)
        durationSeconds = try c.decode(Int.self, forKey: .durationSeconds)
        plannedSeconds = (try? c.decode(Int.self, forKey: .plannedSeconds)) ?? durationSeconds
        taskName = try c.decode(String.self, forKey: .taskName)
        tag = (try? c.decode(String.self, forKey: .tag)) ?? ""
    }

    var formattedDuration: String {
        Self.formatSeconds(durationSeconds)
    }

    var dayNameAndDate: String {
        startedAt.formatted(
            .dateTime
                .weekday(.wide)
                .day()
                .month(.abbreviated)
        )
    }

    var studyHoursRange: String {
        let style = Date.FormatStyle()
            .locale(Locale(identifier: "en_US_POSIX"))
            .hour(.defaultDigits(amPM: .abbreviated))
            .minute(.twoDigits)
        return "\(startedAt.formatted(style)) – \(endedAt.formatted(style))"
    }

    static func formatSeconds(_ total: Int) -> String {
        let mins = total / 60
        let secs = total % 60
        if mins >= 60 {
            let h = mins / 60
            let m = mins % 60
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        } else if mins > 0 {
            return "\(mins)m"
        } else {
            return "\(secs)s"
        }
    }
}

struct TagGroup: Identifiable {
    let tag: String
    let sessions: [StudySession]
    let totalSeconds: Int

    var id: String { tag.isEmpty ? "__untagged__" : tag.lowercased() }
    var displayName: String { tag.isEmpty ? "General" : tag }
    var formattedTotal: String { StudySession.formatSeconds(totalSeconds) }
}

struct AutocompleteMemory: Codable, Sendable {
    var tasks: [String] = []
    var tags: [String] = []
}

@MainActor
final class TickSoundPlayer {
    private var tickPool: [NSSound] = []
    private var milestonePool: [NSSound] = []
    private var tickIndex = 0
    private var milestoneIndex = 0
    private var lastPlayTime: CFTimeInterval = 0

    init() {
        for res in ["tick", "tick_1", "tick_2"] {
            if let tickURL = Bundle.main.url(forResource: res, withExtension: "wav") {
                for _ in 0..<2 {
                    if let s = NSSound(contentsOf: tickURL, byReference: false) {
                        s.volume = 0.85
                        tickPool.append(s)
                    }
                }
            }
        }
        if let popURL = Bundle.main.url(forResource: "milestone", withExtension: "wav") {
            for _ in 0..<4 {
                if let m = NSSound(contentsOf: popURL, byReference: false) {
                    m.volume = 0.90
                    milestonePool.append(m)
                }
            }
        }
    }

    func playTick(isMilestone: Bool) {
        let now = CACurrentMediaTime()
        guard now - lastPlayTime >= 0.024 else { return }
        lastPlayTime = now

        NSHapticFeedbackManager.defaultPerformer.perform(
            isMilestone ? .levelChange : .alignment,
            performanceTime: .now
        )

        if isMilestone, !milestonePool.isEmpty {
            let s = milestonePool[milestoneIndex]
            milestoneIndex = (milestoneIndex + 1) % milestonePool.count
            s.stop()
            s.play()
        } else if !tickPool.isEmpty {
            let s = tickPool[tickIndex]
            tickIndex = (tickIndex + 1) % tickPool.count
            s.stop()
            s.play()
        }
    }
}


@MainActor
final class StudyMusicPlayer {
    private var player: AVAudioPlayer?
    private var fadeWorkItem: DispatchWorkItem?
    private var endCallPlayer: AVAudioPlayer?

    func setVolume(_ vol: Float) {
        fadeWorkItem?.cancel()
        player?.setVolume(vol, fadeDuration: 0.15)
    }

    func play(volume: Float, fromBeginning: Bool = true) {
        fadeWorkItem?.cancel()
        if player == nil, let url = Bundle.main.url(forResource: "study_music", withExtension: "m4a") {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            player?.prepareToPlay()
        }
        guard let p = player else { return }
        if fromBeginning {
            p.currentTime = 0
        }
        p.volume = 0.0
        p.play()
        p.setVolume(volume, fadeDuration: 2.0)
    }

    func fadeOutAndStop(resetToBeginning: Bool) {
        fadeWorkItem?.cancel()
        guard let p = player, p.isPlaying else {
            if resetToBeginning { player?.currentTime = 0 }
            return
        }
        p.setVolume(0.0, fadeDuration: 1.6)
        let work = DispatchWorkItem { [weak p] in
            p?.stop()
            if resetToBeginning {
                p?.currentTime = 0
            }
        }
        fadeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.65, execute: work)
    }

    func playEndCall() {
        if endCallPlayer == nil, let url = Bundle.main.url(forResource: "kakapo_call", withExtension: "m4a") {
            endCallPlayer = try? AVAudioPlayer(contentsOf: url)
            endCallPlayer?.prepareToPlay()
        }
        endCallPlayer?.currentTime = 0
        endCallPlayer?.volume = 0.90
        endCallPlayer?.play()
    }
}

@MainActor
final class SessionStore {
    private static let logger = Logger(subsystem: "com.kanshou.Kakapo", category: "Persistence")
    private let fileURL: URL
    private let memoryURL: URL

    init() {
        let baseDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        let dir = baseDir.appendingPathComponent("Kakapo", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Self.logger.error("Failed to create Application Support directory: \(error.localizedDescription, privacy: .private)")
        }
        self.fileURL = dir.appendingPathComponent("sessions.json")
        self.memoryURL = dir.appendingPathComponent("autocomplete.json")
    }

    func load() -> [StudySession] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([StudySession].self, from: data)
        } catch {
            Self.logger.error("Failed to load sessions: \(error.localizedDescription, privacy: .private)")
            return []
        }
    }

    func save(_ sessions: [StudySession]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(sessions)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            Self.logger.error("Failed to save sessions: \(error.localizedDescription, privacy: .private)")
        }
    }

    func loadMemory() -> AutocompleteMemory {
        guard FileManager.default.fileExists(atPath: memoryURL.path) else { return AutocompleteMemory() }
        do {
            let data = try Data(contentsOf: memoryURL)
            return try JSONDecoder().decode(AutocompleteMemory.self, from: data)
        } catch {
            Self.logger.error("Failed to load autocomplete memory: \(error.localizedDescription, privacy: .private)")
            return AutocompleteMemory()
        }
    }

    func saveMemory(_ mem: AutocompleteMemory) {
        do {
            let data = try JSONEncoder().encode(mem)
            try data.write(to: memoryURL, options: .atomic)
        } catch {
            Self.logger.error("Failed to save autocomplete memory: \(error.localizedDescription, privacy: .private)")
        }
    }
}

@Observable
@MainActor
final class TimerViewModel {
    static let milestoneMinutes: Set<Int> = [25, 45, 60, 90, 120]

    var targetMinutes: Int = 25
    var remainingSeconds: Int = 1500
    var state: TimerState = .idle
    var selectedTab: PopoverTab = .timer
    var selectedHistoryPeriod: HistoryPeriod = .today
    var selectedHistoryTag: String? = nil
    var taskName: String = ""
    var tagName: String = ""
    var isTaskConfirmed: Bool = false
    var showInputRequiredHint: Bool = false

    var isTaskEmpty: Bool {
        taskName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isTagEmpty: Bool {
        tagName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasTaskAndTag: Bool {
        !isTaskEmpty && !isTagEmpty
    }
    var isExpanded: Bool = false
    var isDraggingDial: Bool = false
    var sessions: [StudySession] = []
    var savedTasks: [String] = []
    var savedTags: [String] = []
    var isBreakMode: Bool = false
    var savedStudyMinutes: Int = 25
    var isMusicPlaying: Bool = false
    var musicVolume: Double = 0.45 {
        didSet {
            if isMusicPlaying {
                musicPlayer.setVolume(Float(musicVolume))
            }
        }
    }

    private let store = SessionStore()
    private let tickPlayer = TickSoundPlayer()
    private let musicPlayer = StudyMusicPlayer()
    private var resumeMusicOnResume: Bool = false
    var onSessionCompleted: (() -> Void)?
    private var timer: Timer?
    private var sessionStartDate: Date?
    private var accumulatedElapsedSeconds: Int = 0
    private var lastTickDate: Date?

    init() {
        let loaded = store.load()
        self.sessions = loaded
        var mem = store.loadMemory()
        for s in loaded.reversed() {
            if s.taskName != "Study Session" && !mem.tasks.contains(where: { $0.caseInsensitiveCompare(s.taskName) == .orderedSame }) {
                mem.tasks.insert(s.taskName, at: 0)
            }
            if !s.tag.isEmpty && !mem.tags.contains(where: { $0.caseInsensitiveCompare(s.tag) == .orderedSame }) {
                mem.tags.insert(s.tag, at: 0)
            }
        }
        self.savedTasks = mem.tasks
        self.savedTags = mem.tags
    }

    var milestoneColor: Color {
        if isBreakMode {
            return Color(red: 0.34, green: 0.76, blue: 0.98)  // Calm Sky Blue
        }
        switch targetMinutes {
        case 25: return Color(red: 0.96, green: 0.62, blue: 0.14)  // Warm Amber
        case 45: return Color(red: 0.28, green: 0.76, blue: 0.98)  // Sky Cyan
        case 60: return Color(red: 0.22, green: 0.86, blue: 0.56)  // Emerald
        case 90: return Color(red: 0.54, green: 0.58, blue: 0.98)  // Soft Indigo
        case 120: return Color(red: 0.98, green: 0.78, blue: 0.24) // Champagne Gold
        default: return Color(red: 0.96, green: 0.64, blue: 0.16)  // Warm Golden Yellow
        }
    }

    var milestoneLabel: String? {
        if isBreakMode {
            return "BREAK · REST"
        }
        switch targetMinutes {
        case 25: return "25M · POMODORO"
        case 45: return "45M · FOCUS"
        case 60: return "60M · 1 HOUR"
        case 90: return "90M · DEEP WORK"
        case 120: return "120M · MARATHON"
        default: return nil
        }
    }

    var totalTargetSeconds: Int {
        max(60, targetMinutes * 60)
    }

    var progress: Double {
        let total = Double(totalTargetSeconds)
        guard total > 0 else { return 0 }
        return min(1.0, max(0.0, Double(remainingSeconds) / total))
    }

    var elapsedProgress: Double {
        1.0 - progress
    }

    var formattedTime: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var allAvailableTags: [String] {
        var result = savedTags
        for s in sessions where !s.tag.isEmpty {
            if !result.contains(where: { $0.caseInsensitiveCompare(s.tag) == .orderedSame }) {
                result.append(s.tag)
            }
        }
        return result
    }

    func taskSuggestions(for query: String) -> [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return Array(savedTasks.prefix(5)) }
        return savedTasks.filter {
            $0.localizedCaseInsensitiveContains(q) && $0.caseInsensitiveCompare(q) != .orderedSame
        }.prefix(5).map { $0 }
    }

    func tagSuggestions(for query: String) -> [String] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return Array(allAvailableTags.prefix(5)) }
        return allAvailableTags.filter {
            $0.localizedCaseInsensitiveContains(q) && $0.caseInsensitiveCompare(q) != .orderedSame
        }.prefix(5).map { $0 }
    }

    func confirmTaskAndTagWithoutStarting() {
        let t = taskName.trimmingCharacters(in: .whitespacesAndNewlines)
        let g = tagName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty {
            rememberTask(t)
            isTaskConfirmed = true
        }
        if !g.isEmpty {
            rememberTag(g)
        }
    }

    private static let maxTaskLength = 120
    private static let maxTagLength = 40

    func rememberTask(_ t: String) {
        let clean = String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTaskLength))
        guard !clean.isEmpty else { return }
        savedTasks.removeAll { $0.caseInsensitiveCompare(clean) == .orderedSame }
        savedTasks.insert(clean, at: 0)
        if savedTasks.count > 40 { savedTasks = Array(savedTasks.prefix(40)) }
        store.saveMemory(AutocompleteMemory(tasks: savedTasks, tags: savedTags))
    }

    func rememberTag(_ g: String) {
        let clean = String(g.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTagLength))
        guard !clean.isEmpty else { return }
        savedTags.removeAll { $0.caseInsensitiveCompare(clean) == .orderedSame }
        savedTags.insert(clean, at: 0)
        if savedTags.count > 30 { savedTags = Array(savedTags.prefix(30)) }
        store.saveMemory(AutocompleteMemory(tasks: savedTasks, tags: savedTags))
    }

    func sessions(for period: HistoryPeriod, tag: String? = nil) -> [StudySession] {
        let cal = Calendar.current
        let now = Date()
        return sessions.filter { session in
            let inPeriod: Bool = switch period {
            case .today: cal.isDateInToday(session.endedAt)
            case .weekly: cal.isDate(session.endedAt, equalTo: now, toGranularity: .weekOfYear)
            case .monthly: cal.isDate(session.endedAt, equalTo: now, toGranularity: .month)
            case .yearly: cal.isDate(session.endedAt, equalTo: now, toGranularity: .year)
            }
            guard inPeriod else { return false }
            if let tag, !tag.isEmpty {
                return session.tag.caseInsensitiveCompare(tag) == .orderedSame
            }
            return true
        }
    }

    func tagGroups(for period: HistoryPeriod, filterTag: String? = nil) -> [TagGroup] {
        let list = sessions(for: period, tag: filterTag)
        var order: [String] = []
        var grouped: [String: [StudySession]] = [:]

        for s in list {
            let key = s.tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if grouped[key] == nil {
                order.append(key)
                grouped[key] = []
            }
            grouped[key]?.append(s)
        }

        // Put tagged groups first, untagged ("") last
        let sortedKeys = order.sorted { a, b in
            if a.isEmpty != b.isEmpty { return !a.isEmpty }
            return false
        }

        return sortedKeys.compactMap { key in
            guard let items = grouped[key], let first = items.first else { return nil }
            let total = items.reduce(0) { $0 + $1.durationSeconds }
            return TagGroup(tag: first.tag.trimmingCharacters(in: .whitespacesAndNewlines), sessions: items, totalSeconds: total)
        }
    }

    func totalSeconds(for period: HistoryPeriod, tag: String? = nil) -> Int {
        sessions(for: period, tag: tag).reduce(0) { $0 + $1.durationSeconds }
    }

    func formattedTotal(for period: HistoryPeriod, tag: String? = nil) -> String {
        let secs = totalSeconds(for: period, tag: tag)
        if secs == 0 { return "0m" }
        return StudySession.formatSeconds(secs)
    }

    var todayTotalSeconds: Int {
        totalSeconds(for: .today)
    }

    var todayGoalProgress: Double {
        let goalSeconds = 8.0 * 3600.0
        return min(1.0, Double(todayTotalSeconds) / goalSeconds)
    }

    var formattedTodayTotal: String {
        formattedTotal(for: .today)
    }

    func setMinutes(_ minutes: Int) {
        let clamped = min(120, max(1, minutes))
        if state == .completed {
            state = .idle
        }
        guard state == .idle || state == .paused else { return }
        if clamped != targetMinutes {
            tickPlayer.playTick(isMilestone: Self.milestoneMinutes.contains(clamped))
        }
        targetMinutes = clamped
        remainingSeconds = clamped * 60
        accumulatedElapsedSeconds = 0
        if state == .paused {
            state = .idle
        }
    }

    func adjustMinutes(by delta: Int) {
        setMinutes(targetMinutes + delta)
    }

    func adjustActiveSession(byMinutes delta: Int) {
        if state == .idle || state == .completed {
            adjustMinutes(by: delta)
            return
        }
        // Running or paused: adjust both remainingSeconds and targetMinutes safely
        let deltaSec = delta * 60
        let newRemaining = max(10, remainingSeconds + deltaSec)
        let newTarget = min(180, max(1, targetMinutes + delta))
        targetMinutes = newTarget
        remainingSeconds = min(newTarget * 60, newRemaining)
        tickPlayer.playTick(isMilestone: Self.milestoneMinutes.contains(newTarget))
    }

    func startBreak(minutes: Int) {
        if !isBreakMode {
            savedStudyMinutes = targetMinutes
        }
        isBreakMode = true
        targetMinutes = minutes
        remainingSeconds = minutes * 60
        accumulatedElapsedSeconds = 0
        sessionStartDate = Date()
        lastTickDate = Date()
        state = .running
        startTimerLoop()
    }

    func skipBreakOrResetToStudy() {
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
        if isBreakMode {
            isBreakMode = false
            targetMinutes = savedStudyMinutes
        }
        stopMusicSmoothly(resetToBeginning: true)
        state = .idle
        isTaskConfirmed = false
        remainingSeconds = targetMinutes * 60
        accumulatedElapsedSeconds = 0
        sessionStartDate = nil
    }

    func endSessionNow() {
        if isBreakMode {
            skipBreakOrResetToStudy()
            return
        }
        let elapsed = currentElapsedSeconds()
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
        stopMusicSmoothly(resetToBeginning: true)
        if elapsed >= 5 {
            logSession(durationSeconds: elapsed)
            musicPlayer.playEndCall()
            savedStudyMinutes = targetMinutes
            state = .completed
        } else {
            state = .idle
            isTaskConfirmed = false
            remainingSeconds = targetMinutes * 60
        }
        accumulatedElapsedSeconds = 0
        sessionStartDate = nil
    }

    func toggleMusic() {
        isMusicPlaying.toggle()
        resumeMusicOnResume = false
        if isMusicPlaying {
            musicPlayer.play(volume: Float(musicVolume), fromBeginning: true)
        } else {
            musicPlayer.fadeOutAndStop(resetToBeginning: true)
        }
    }

    private func stopMusicSmoothly(resetToBeginning: Bool) {
        resumeMusicOnResume = false
        if isMusicPlaying {
            isMusicPlaying = false
            musicPlayer.fadeOutAndStop(resetToBeginning: resetToBeginning)
        }
    }

    func toggleStartPause() {
        switch state {
        case .idle:
            guard hasTaskAndTag else {
                showInputRequiredHint = true
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                return
            }
            showInputRequiredHint = false
            confirmTaskAndTagWithoutStarting()
            startNewSession()
        case .running:
            pauseSession()
        case .paused:
            resumeSession()
        case .completed:
            guard hasTaskAndTag else {
                skipBreakOrResetToStudy()
                showInputRequiredHint = true
                NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                return
            }
            showInputRequiredHint = false
            skipBreakOrResetToStudy()
            confirmTaskAndTagWithoutStarting()
            startNewSession()
        }
    }

    func reset() {
        skipBreakOrResetToStudy()
    }

    func saveCurrentProgressAndReset() {
        let elapsed = currentElapsedSeconds()
        if elapsed >= 10 {
            logSession(durationSeconds: elapsed)
        }
        reset()
    }

    func deleteSession(_ session: StudySession) {
        sessions.removeAll { $0.id == session.id }
        store.save(sessions)
    }

    func clearHistory() {
        sessions.removeAll()
        store.save(sessions)
    }

    private func startNewSession() {
        if remainingSeconds <= 0 {
            remainingSeconds = targetMinutes * 60
        }
        accumulatedElapsedSeconds = 0
        sessionStartDate = Date()
        lastTickDate = Date()
        state = .running
        startTimerLoop()
    }

    private func pauseSession() {
        if let last = lastTickDate {
            accumulatedElapsedSeconds += Int(Date().timeIntervalSince(last))
        }
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
        state = .paused
        if isMusicPlaying {
            resumeMusicOnResume = true
            isMusicPlaying = false
            musicPlayer.fadeOutAndStop(resetToBeginning: false)
        }
    }

    private func resumeSession() {
        if sessionStartDate == nil {
            sessionStartDate = Date()
        }
        lastTickDate = Date()
        state = .running
        startTimerLoop()
        if resumeMusicOnResume {
            resumeMusicOnResume = false
            isMusicPlaying = true
            musicPlayer.play(volume: Float(musicVolume), fromBeginning: false)
        }
    }

    private func currentElapsedSeconds() -> Int {
        var total = accumulatedElapsedSeconds
        if state == .running, let last = lastTickDate {
            total += Int(Date().timeIntervalSince(last))
        }
        return total
    }

    private func startTimerLoop() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        guard state == .running, let last = lastTickDate else { return }
        let now = Date()
        let delta = Int(now.timeIntervalSince(last))
        guard delta >= 1 else { return }

        lastTickDate = last.addingTimeInterval(TimeInterval(delta))
        accumulatedElapsedSeconds += delta
        remainingSeconds = max(0, remainingSeconds - delta)

        if remainingSeconds == 0 {
            finishSession()
        }
    }

    private func finishSession() {
        timer?.invalidate()
        timer = nil
        lastTickDate = nil
        stopMusicSmoothly(resetToBeginning: true)
        musicPlayer.playEndCall()

        if isBreakMode {
            isBreakMode = false
            targetMinutes = savedStudyMinutes
            remainingSeconds = savedStudyMinutes * 60
            accumulatedElapsedSeconds = 0
            sessionStartDate = nil
            state = .idle
            return
        }

        savedStudyMinutes = targetMinutes
        selectedTab = .timer
        state = .completed
        let duration = max(accumulatedElapsedSeconds, targetMinutes * 60)
        logSession(durationSeconds: duration)
        onSessionCompleted?()
    }

    private func logSession(durationSeconds: Int) {
        let now = Date()
        let start = sessionStartDate ?? now.addingTimeInterval(TimeInterval(-durationSeconds))
        let trimmedTask = String(taskName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTaskLength))
        let trimmedTag = String(tagName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxTagLength))
        let title = trimmedTask.isEmpty ? "Study Session" : trimmedTask
        if !trimmedTask.isEmpty { rememberTask(trimmedTask) }
        if !trimmedTag.isEmpty { rememberTag(trimmedTag) }

        let entry = StudySession(
            startedAt: start,
            endedAt: now,
            plannedSeconds: targetMinutes * 60,
            durationSeconds: durationSeconds,
            taskName: title,
            tag: trimmedTag
        )
        sessions.insert(entry, at: 0)
        store.save(sessions)
    }
}
