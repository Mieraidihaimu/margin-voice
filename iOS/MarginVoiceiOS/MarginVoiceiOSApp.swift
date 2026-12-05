import MarginVoiceCore
import SwiftUI

@main
struct MarginVoiceiOSApp: App {
    @StateObject private var appState = IOSAppState()

    var body: some Scene {
        WindowGroup {
            IOSRootView(
                appState: appState,
                writingState: appState.writingState,
                readingState: appState.readingState
            )
        }
    }
}

struct IOSRootView: View {
    @ObservedObject var appState: IOSAppState
    @ObservedObject var writingState: WritingPracticeState
    @ObservedObject var readingState: ReadingPracticeState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            NavigationStack(path: $appState.frameworksNavPath) {
                IOSFrameworkPickerView(appState: appState)
                    .navigationTitle("Frameworks")
                    .toolbar { settingsToolbarItem }
                    .navigationDestination(for: String.self) { sessionId in
                        IOSSessionDetailView(appState: appState, sessionId: sessionId)
                    }
            }
            .onChange(of: appState.frameworksNavPath) { oldPath, newPath in
                appState.handleNavigationPop(oldPath: oldPath, newPath: newPath)
            }
            .tabItem {
                Label("Frameworks", systemImage: "square.grid.2x2")
            }
            .tag(IOSTab.frameworks)

            NavigationStack {
                IOSWritingPracticeView(
                    practiceState: writingState,
                    whisperState: appState.whisperState
                )
                .navigationTitle("Practice")
                .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Practice", systemImage: "text.quote")
            }
            .badge(writingState.overview.dueCount)
            .tag(IOSTab.writing)

            NavigationStack {
                IOSReadingPracticeView(
                    readingState: readingState,
                    whisperState: appState.whisperState
                )
                .navigationTitle("Reading")
                .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Reading", systemImage: "gauge.with.dots.needle.67percent")
            }
            .tag(IOSTab.reading)

            NavigationStack(path: $appState.historyNavPath) {
                IOSHistoryTimelineView(appState: appState)
                    .navigationTitle("Timeline")
                    .toolbar { settingsToolbarItem }
                    .navigationDestination(for: String.self) { sessionId in
                        IOSSessionDetailView(appState: appState, sessionId: sessionId)
                    }
            }
            .onChange(of: appState.historyNavPath) { oldPath, newPath in
                appState.handleNavigationPop(oldPath: oldPath, newPath: newPath)
            }
            .tabItem {
                Label("Timeline", systemImage: "chart.xyaxis.line")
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
            IOSSettingsSheet(appState: appState)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { writingState.activeBite != nil },
                set: { if !$0 { writingState.closeActiveBite() } }
            )
        ) {
            IOSWritingBiteFlowView(
                practiceState: writingState,
                whisperState: appState.whisperState
            )
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { readingState.activeSession != nil },
                set: { if !$0 { readingState.closeActiveDrill() } }
            )
        ) {
            IOSReadingDrillFlowView(
                readingState: readingState,
                whisperState: appState.whisperState
            )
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
        ToolbarItem(placement: .topBarLeading) {
            Button {
                appState.isSettingsPresented = true
            } label: {
                Image(systemName: "gearshape")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }
}

private struct IOSSessionDetailView: View {
    @ObservedObject var appState: IOSAppState
    let sessionId: String

    var body: some View {
        ZStack(alignment: .bottom) {
            IOSSessionTimelineView(appState: appState)
            if !appState.isEditingTake {
                IOSVoiceBar(appState: appState)
            }
        }
        .navigationTitle(appState.activeDetail?.session.title ?? "Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(appState.isRecording)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let detail = appState.activeDetail,
                   !detail.takes.isEmpty,
                   let exportURL = appState.exportMarkdownFileURL() {
                    ShareLink(item: exportURL) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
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
