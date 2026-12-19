import SwiftUI
import UniformTypeIdentifiers

private let acceptedDropTypes = [UTType.fileURL]

struct Dashboard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue

    @State private var isDropTargeted = false
    @State private var isFileImporterPresented = false

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .system
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            CoreDivider()

            VStack(spacing: CoreMetrics.sectionSpacing) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: CoreMetrics.sectionSpacing) {
                        quarantinePanel
                            .frame(
                                minWidth: MacKitLayout.dashboardPrimaryPanelMinWidth,
                                idealWidth: 316,
                                maxWidth: .infinity
                            )
                        recentAppsPanel
                            .frame(
                                minWidth: MacKitLayout.dashboardRecentPanelMinWidth,
                                idealWidth: 384,
                                maxWidth: .infinity
                            )
                    }

                    VStack(spacing: CoreMetrics.sectionSpacing) {
                        quarantinePanel
                        recentAppsPanel
                    }
                }

                statusBar
            }
            .padding(CoreSpacing.l)
        }
        .frame(
            minWidth: 0,
            idealWidth: MacKitLayout.windowWidth,
            maxWidth: .infinity,
            minHeight: 0,
            idealHeight: MacKitLayout.windowHeight,
            maxHeight: .infinity
        )
        .fileImporter(
            isPresented: $isFileImporterPresented,
            allowedContentTypes: [.applicationBundle],
            allowsMultipleSelection: true,
            onCompletion: handleFileImport
        )
        .task {
            appState.refreshRecentApps()
        }
        .animation(
            reduceMotion ? nil : CoreMotion.standard,
            value: isDropTargeted
        )
    }

    private var header: some View {
        CorePageHeader(
            title: gatePassCopy("App 放行", "App Access", language: language)
        ) {
            HStack(spacing: CoreMetrics.pageHeaderActionGap) {

                CoreStatusPill(
                    text: appState.isGatekeeperAssessmentEnabled
                        ? gatePassCopy("Gatekeeper 已启用", "Gatekeeper on", language: language)
                        : gatePassCopy("Gatekeeper 已关闭", "Gatekeeper off", language: language),
                    systemImage: appState.isGatekeeperAssessmentEnabled ? "checkmark.shield.fill" : "exclamationmark.triangle.fill",
                    color: appState.isGatekeeperAssessmentEnabled ? CoreColor.success : CoreColor.warning
                )
            }
        }
    }

    private var quarantinePanel: some View {
        CorePanel(padding: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: CoreRadius.panel, style: .continuous)
                    .fill(CoreColor.accent.opacity(isDropTargeted ? 0.15 : 0.08))

                RoundedRectangle(cornerRadius: CoreRadius.panel, style: .continuous)
                    .strokeBorder(
                        CoreColor.accent.opacity(isDropTargeted ? 0.75 : 0.28),
                        style: StrokeStyle(
                            lineWidth: isDropTargeted ? 2 : 1,
                            dash: isDropTargeted ? [] : [8, 4]
                        )
                    )

                VStack(alignment: .leading, spacing: CoreSpacing.l) {
                    ZStack {
                        RoundedRectangle(cornerRadius: CoreRadius.panel, style: .continuous)
                            .fill(CoreColor.accent)
                        Image(systemName: appState.doneQuarantine ? "checkmark" : "lock.open.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(CoreColor.onAccent)
                    }
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: CoreSpacing.s) {
                        Text(isDropTargeted
                             ? gatePassCopy("松开即可处理", "Release to process", language: language)
                             : gatePassCopy("解除 App 隔离", "Remove App quarantine", language: language))
                            .coreTypography(CoreTypography.sectionTitle)
                            .foregroundStyle(CoreColor.textPrimary)
                        Text(gatePassCopy(
                            "拖入或选择你确认来源可信的 .app。MacKit 只移除下载隔离属性，不会更改 Gatekeeper 设置。",
                            "Drop or choose an .app you trust. MacKit only removes its quarantine attribute and does not change Gatekeeper settings.",
                            language: language
                        ))
                            .coreTypography(CoreTypography.body)
                            .foregroundStyle(CoreColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: CoreSpacing.s)

                    Button {
                        isFileImporterPresented = true
                    } label: {
                        Label(gatePassCopy("选择 App…", "Choose App…", language: language), systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(height: CoreMetrics.controlHeightLarge)
                    .font(CoreTypography.controlFont)
                    .tint(CoreColor.accent)
                    .disabled(appState.isLoading)
                    .keyboardShortcut("o", modifiers: .command)

                    Label(gatePassCopy("支持一次选择多个 App", "You can choose multiple apps", language: language), systemImage: "checkmark.shield")
                        .font(CoreTypography.captionFont)
                        .foregroundStyle(CoreColor.textSecondary)
                }
                .padding(CoreSpacing.l)
            }
            .onDrop(
                of: acceptedDropTypes,
                delegate: DropQuarantine(appState: appState, isTargeted: $isDropTargeted)
            )
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 280, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(gatePassCopy("解除 App 隔离", "Remove App quarantine", language: language))
    }

    @State private var scope = 0

    private var visibleApps: [RecentApp] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return appState.recentApps.filter { app in
            switch scope {
            case 0: return app.assessment != .accepted
            case 1: return (app.installedAt ?? .distantPast) >= cutoff
            default: return true
            }
        }
    }

    private var recentAppsPanel: some View {
        CorePanel {
            VStack(alignment: .leading, spacing: CoreSpacing.m) {
                HStack(alignment: .center, spacing: CoreSpacing.m) {
                    VStack(alignment: .leading, spacing: CoreSpacing.xs) {
                        Picker("", selection: $scope) {
                            Text(gatePassCopy("待检查", "Review", language: language)).tag(0)
                            Text(gatePassCopy("近 7 天", "7 days", language: language)).tag(1)
                            Text(gatePassCopy("全部", "All", language: language)).tag(2)
                        }.labelsHidden().pickerStyle(.segmented)
                        Text(gatePassCopy("系统评估仅供参考 · 未试运行", "Policy check only · apps were not launched", language: language))
                            .coreTypography(CoreTypography.caption)
                            .foregroundStyle(CoreColor.textSecondary)
                    }

                    Spacer()

                    Button {
                        appState.refreshRecentApps(force: true)
                    } label: {
                        if appState.isScanningRecentApps {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .frame(width: CoreMetrics.controlHeightCompact, height: CoreMetrics.controlHeightCompact)
                    .disabled(appState.isScanningRecentApps)
                    .help(gatePassCopy("重新评估所有 App", "Reassess all apps", language: language))
                    .accessibilityLabel(gatePassCopy("重新评估所有 App", "Reassess all apps", language: language))
                }

                CoreDivider()

                Group {
                    if appState.isScanningRecentApps && appState.recentApps.isEmpty {
                        CoreEmptyStateView(
                            title: gatePassCopy("正在扫描", "Scanning", language: language),
                            systemImage: "magnifyingglass",
                            description: gatePassCopy("正在检查应用程序文件夹…", "Checking your Applications folders…", language: language),
                            showsProgress: true
                        )
                    } else if visibleApps.isEmpty {
                        CoreEmptyStateView(
                            title: gatePassCopy("没有符合筛选条件的 App", "No matching apps", language: language),
                            systemImage: "checkmark.circle",
                            description: gatePassCopy("已检查 /Applications 和当前用户的 Applications 文件夹。", "Checked /Applications and your user Applications folder.", language: language)
                        )
                    } else {
                        ScrollView {
                            LazyVStack(spacing: CoreSpacing.xs) {
                                ForEach(visibleApps) { app in
                                    if scope == 0 {
                                        RecentAppRow(app: app)
                                    } else {
                                        RecentAppRow(app: app, onProcess: {
                                            processApplications([app.url])
                                        })
                                        .onDrag { appDragProvider(for: app) }
                                    }
                                }
                            }
                            .padding(.vertical, CoreSpacing.xs)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 280, maxHeight: .infinity)
    }

    private var statusBar: some View {
        HStack(spacing: CoreSpacing.s) {
            if appState.isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: statusIcon)
                    .foregroundStyle(statusColor)
                    .accessibilityHidden(true)
            }

            Text(statusText)
                .coreTypography(CoreTypography.caption)
                .foregroundStyle(CoreColor.textSecondary)
                .lineLimit(2)

            Spacer()
        }
        .frame(minHeight: CoreSpacing.xl)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var statusText: String {
        if !appState.status.isEmpty {
            return localizedMacKitStatus(appState.status, language: language)
        }
        return gatePassCopy("准备就绪。请只处理你确认来源可信的 App。", "Ready. Only process apps from sources you trust.", language: language)
    }

    private var statusIcon: String {
        if appState.doneQuarantine { return "checkmark.circle.fill" }
        return "info.circle"
    }

    private var statusColor: Color {
        if appState.doneQuarantine { return CoreColor.success }
        return CoreColor.textSecondary
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            processApplications(urls)
        case .failure(let error):
            appState.status = error.localizedDescription
        }
    }

    private func processApplications(_ urls: [URL]) {
        let applications = urls.filter { $0.pathExtension.lowercased() == "app" }
        guard !applications.isEmpty else {
            appState.status = gatePassCopy("请选择 .app 应用程序。", "Choose an .app application.", language: language)
            return
        }

        appState.multiDrop = applications.count > 1
        appState.status = applications.count > 1
            ? gatePassCopy("正在处理 \(applications.count) 个 App…", "Processing \(applications.count) apps…", language: language)
            : gatePassCopy("正在移除 App 的隔离标记…", "Removing the App quarantine attribute…", language: language)
        appState.isLoading = true

        Task {
            for application in applications {
                await removeQuarantine(path: application.path, appState: appState)
            }
            await MainActor.run {
                appState.refreshRecentApps()
            }
        }
    }
}

private func appDragProvider(for app: RecentApp) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.registerDataRepresentation(
        forTypeIdentifier: UTType.fileURL.identifier,
        visibility: .all
    ) { completion in
        completion(app.url.dataRepresentation, nil)
        return nil
    }
    return provider
}

private struct RecentAppRow: View {
    let app: RecentApp
    var onProcess: (() -> Void)? = nil


    var body: some View {
        HStack(spacing: CoreSpacing.m) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                .resizable()
                .interpolation(.high)
                .frame(width: CoreSpacing.xxl, height: CoreSpacing.xxl)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: CoreSpacing.xs) {
                Text(app.name)
                    .coreTypography(CoreTypography.control)
                    .foregroundStyle(CoreColor.textPrimary)
                    .lineLimit(1)
                Text(summary)
                    .coreTypography(CoreTypography.caption)
                    .foregroundStyle(CoreColor.textSecondary)
            }

            Spacer(minLength: CoreSpacing.m)

            if let onProcess {
                Button(gatePassCopy("解除", "Remove", language: language)) {
                    onProcess()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .frame(height: CoreMetrics.controlHeightCompact)
                .font(CoreTypography.controlFont)
                .help(gatePassCopy("移除 \(app.name) 的下载隔离属性", "Remove the quarantine attribute from \(app.name)", language: language))
            } else {
                Button(gatePassCopy("定位", "Show", language: language)) {
                    NSWorkspace.shared.activateFileViewerSelecting([app.url])
                }.controlSize(.small)
            }
        }
        .padding(.horizontal, CoreSpacing.m)
        .padding(.vertical, CoreSpacing.s)
        .background(CoreColor.controlBackground, in: RoundedRectangle(cornerRadius: CoreRadius.row, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(app.name + ", " + summary)
    }

    private var summary: String {
        let label: String
        switch app.assessment {
        case .accepted: label = gatePassCopy("评估通过", "Accepted", language: language)
        case .rejected: label = gatePassCopy("系统评估拒绝", "Policy rejected", language: language)
        case .unknown: label = gatePassCopy("评估未完成", "Inconclusive", language: language)
        case .missingExecutable: label = gatePassCopy("未找到可执行程序", "Executable unavailable", language: language)
        }
        guard let date = app.installedAt else { return label }
        return label + " · " + date.formatted(date: .numeric, time: .omitted)
    }

    @AppStorage(AppLanguage.storageKey) private var languageRaw = AppLanguage.system.rawValue

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .system
    }
}

