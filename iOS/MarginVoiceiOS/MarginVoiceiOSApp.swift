import SwiftUI

@main
struct MarginVoiceiOSApp: App {
    @StateObject private var appState = IOSAppState()

    var body: some Scene {
        WindowGroup {
            IOSRootView(appState: appState)
        }
    }
}

struct IOSRootView: View {
    @ObservedObject var appState: IOSAppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            NavigationStack {
                IOSFrameworkPickerView(appState: appState)
                    .navigationTitle("Frameworks")
                    .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Frameworks", systemImage: "square.grid.2x2")
            }
            .tag(IOSTab.frameworks)

            NavigationStack {
                ZStack(alignment: .bottom) {
                    IOSSessionTimelineView(appState: appState)
                    IOSVoiceBar(appState: appState)
                }
                .navigationTitle(appState.activeDetail?.session.title ?? "Session")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    settingsToolbarItem
                    ToolbarItem(placement: .topBarTrailing) {
                        if let exportURL = appState.exportMarkdownFileURL() {
                            ShareLink(item: exportURL) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }
            .tabItem {
                Label("Session", systemImage: "waveform.path")
            }
            .tag(IOSTab.session)

            NavigationStack {
                IOSHistoryTimelineView(appState: appState)
                    .navigationTitle("Timeline")
                    .toolbar { settingsToolbarItem }
            }
            .tabItem {
                Label("Timeline", systemImage: "chart.xyaxis.line")
            }
            .tag(IOSTab.history)
        }
        .sheet(item: $appState.pendingFrameworkForStart) { framework in
            IOSStartSessionSheet(framework: framework) { title, preIntensity in
                appState.startSession(framework: framework, customTitle: title, intensityPre: preIntensity)
            }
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
            }
        }
    }
}
