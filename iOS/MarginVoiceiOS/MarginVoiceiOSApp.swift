import Combine
import MarginVoiceCore
import MarginVoiceUI
import SwiftUI
import UIKit

enum MVTheme {
    static let paperBackground = Studio.paper
    static let cardSurface = Studio.surface
    static let subtleSurface = Studio.muted
    static let hairlineBorder = Studio.border
    static let accent = Studio.accent
    static let warmAmber = Studio.amber
}

extension View {
    func mvEditorialCard(cornerRadius: CGFloat = 14, highlighted: Bool = false) -> some View {
        studioCard(radius: cornerRadius, highlighted: highlighted)
    }
}

@main
struct MarginVoiceiOSApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appState = IOSAppState()

    init() {
        Self.configureEditorialNavigationAppearance()
    }

    private static func configureEditorialNavigationAppearance() {
        let baseDescriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
        if let serifDescriptor = baseDescriptor.withDesign(.serif) {
            let boldSerifDescriptor = serifDescriptor.withSymbolicTraits(.traitBold) ?? serifDescriptor
            let largeFont = UIFont(descriptor: boldSerifDescriptor, size: 34)
            UINavigationBar.appearance().largeTitleTextAttributes = [
                .font: largeFont
            ]
        }
    }

    var body: some Scene {
        WindowGroup {
            IOSRootView(
                appState: appState,
                writingState: appState.writingState,
                readingState: appState.readingState
            )
            .tint(MVTheme.accent)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                appState.vocalCoachState.interruptAudio()
                appState.voiceModels.pauseSpeech()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                appState.voiceModels.resumeSpeech()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                Task { await appState.voiceModels.suspend() }
            }
        }
    }
}

struct IOSRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var appState: IOSAppState
    @ObservedObject var writingState: WritingPracticeState
    let readingState: ReadingPracticeState
    @State private var isReadingDrillPresented = false
    @State private var isVocalCoachRecording = false

    private var keepScreenAwake: Bool {
        scenePhase == .active && (appState.selectedTab == .reading || isReadingDrillPresented
                                  || appState.isRecording || isVocalCoachRecording)
    }

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            NavigationStack(path: $appState.frameworksNavPath) {
                IOSFrameworkPickerView(appState: appState)
                    .navigationTitle("Decompress")
                    .toolbarTitleDisplayMode(.inlineLarge)
                    .toolbar { settingsToolbarItem }
                    .navigationDestination(for: String.self) { sessionId in
                        IOSSessionDetailView(appState: appState, sessionId: sessionId)
                    }
            }
            .onChange(of: appState.frameworksNavPath) { oldPath, newPath in
                appState.handleNavigationPop(oldPath: oldPath, newPath: newPath)
            }
            .tabItem {
                Label("Decompress", systemImage: "wind")
            }
            .tag(IOSTab.frameworks)

            NavigationStack {
                IOSWritingPracticeView(practiceState: writingState)
                .navigationTitle("Articulate")
                .toolbarTitleDisplayMode(.inlineLarge)
                .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Articulate", systemImage: "text.alignleft")
            }
            .tag(IOSTab.writing)

            NavigationStack {
                IOSReadingPracticeView(readingState: readingState)
                .navigationTitle("Read")
                .toolbarTitleDisplayMode(.inlineLarge)
                .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Read", systemImage: "book")
            }
            .tag(IOSTab.reading)

            NavigationStack {
                IOSVocalCoachView(
                    session: appState.vocalCoachState,
                    voiceModels: appState.voiceModels,
                    isSelected: appState.selectedTab == .vocalCoach
                )
                .toolbar { settingsToolbarItem }
                .onChange(of: appState.isSettingsPresented) { _, presented in
                    if presented { appState.vocalCoachState.endPractice() }
                }
            }
            .tabItem {
                Label("Vocal Coach", systemImage: "waveform")
            }
            .tag(IOSTab.vocalCoach)

            NavigationStack(path: $appState.historyNavPath) {
                IOSHistoryTimelineView(appState: appState)
                    .navigationTitle("Journal")
                    .toolbarTitleDisplayMode(.inlineLarge)
                    .toolbar { settingsToolbarItem }
                    .navigationDestination(for: String.self) { sessionId in
                        IOSSessionDetailView(appState: appState, sessionId: sessionId)
                    }
            }
            .onChange(of: appState.historyNavPath) { oldPath, newPath in
                appState.handleNavigationPop(oldPath: oldPath, newPath: newPath)
            }
            .tabItem {
                Label("Journal", systemImage: "text.book.closed")
            }
            .tag(IOSTab.history)
        }
        .sheet(isPresented: $appState.isCompletionCheckInPresented) {
            if let detail = appState.activeDetail {
                IOSCompletionCheckInSheet(detail: detail) { postIntensity in
                    appState.completeActiveSession(intensityPost: postIntensity)
                }
            }
        }
        .sheet(isPresented: $appState.isSettingsPresented) {
            IOSSettingsSheet(appState: appState, voiceModels: appState.voiceModels)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { writingState.activeBite != nil },
                set: { if !$0 { writingState.closeActiveBite() } }
            )
        ) {
            IOSWritingBiteFlowView(
                practiceState: writingState,
                voiceModels: appState.voiceModels
            )
        }
        .fullScreenCover(
            isPresented: $isReadingDrillPresented,
            onDismiss: {
                if readingState.activeSession != nil {
                    readingState.closeActiveDrill()
                }
            }
        ) {
            IOSReadingDrillFlowView(
                readingState: readingState,
                voiceModels: appState.voiceModels
            )
        }
        .onReceive(readingState.$activeSession.map { $0 != nil }.removeDuplicates()) {
            isReadingDrillPresented = $0
        }
        .onReceive(appState.vocalCoachState.$activity.map { $0 == .recording }.removeDuplicates()) {
            isVocalCoachRecording = $0
        }
        .onChange(of: keepScreenAwake, initial: true) { _, awake in
            UIApplication.shared.isIdleTimerDisabled = awake
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            Task { await appState.voiceModels.unload() }
        }
        .alert(
            "MarginVoice",
            isPresented: Binding(
                get: { appState.errorMessage != nil },
                set: { if !$0 { appState.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.errorMessage = nil
            }
        } message: {
            Text(appState.errorMessage ?? "")
        }
    }

    private var settingsToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                appState.isSettingsPresented = true
            } label: {
                Image(systemName: "gearshape")
                    .accessibilityLabel("Settings")
            }
        }
    }
}

private struct IOSSessionDetailView: View {
    @ObservedObject var appState: IOSAppState
    let sessionId: String

    var body: some View {
        IOSSessionTimelineView(appState: appState)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !appState.isEditingTake {
                    IOSVoiceBar(appState: appState, voiceModels: appState.voiceModels)
                }
            }
            .background(MVTheme.paperBackground.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            .navigationBarBackButtonHidden(appState.isRecording)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let detail = appState.activeDetail {
                        if !detail.takes.isEmpty, let exportURL = appState.exportMarkdownFileURL() {
                            ShareLink(item: exportURL) {
                                Image(systemName: "square.and.arrow.up")
                                    .frame(minWidth: 36, minHeight: 36)
                            }
                        }

                        if detail.session.isCompleted {
                            Button("Reopen") {
                                appState.reopenActiveSession()
                            }
                            .font(.subheadline)
                        } else {
                            Button("Done") {
                                appState.isCompletionCheckInPresented = true
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            .onAppear {
                if appState.activeDetail?.session.id != sessionId,
                   let detail = try? appState.sessionStore.fetchSessionDetail(sessionId: sessionId) {
                    appState.activeDetail = detail
                }
            }
    }
}
