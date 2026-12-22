import AppKit

/// 设置窗口：全部代码构建，无 xib。
@MainActor
final class SettingsWindowController: NSObject {
    private let window: NSWindow
    private let scrollView = NSScrollView()
    private let documentView = NSView()
    private let stack = NSStackView()
    /// 底部固定按钮栏（不随内容滚动）
    private let bottomBar = NSView()
    private let bottomButtonRow = NSStackView()

    private var intervalField: NSTextField!
    private var defaultThresholdField: NSTextField!
    private var updateFreqPopup: NSPopUpButton!
    private let updateStatusLabel = NSTextField(labelWithString: "")
    private var launchAtLoginCheck: NSButton!
    // 联并千行
    private var lbqhCheck: NSButton!
    private var lbqhURLField: NSTextField!
    private var lbqhKeyField: NSTextField!
    private var lbqhMenuCheck: NSButton!
    private var lbqhThresholdField: NSTextField!

    private struct SiteRowControls {
        let name: NSTextField
        let enabled: NSButton
        let url: NSTextField
        let token: NSSecureTextField
        let provider: NSPopUpButton
        let threshold: NSTextField
        let showBalance: NSButton
        let showToday: NSButton
        let showMonth: NSButton
    }
    private var rowControls: [SiteRowControls] = []

    private var config: AppConfig
    var onSave: ((AppConfig) -> Void)?
    var onCheckUpdate: (() -> Void)?

    init(config: AppConfig) {
        self.config = config
        self.window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 560),
                               styleMask: [.titled, .closable, .resizable],
                               backing: .buffered, defer: false)
        super.init()
        window.title = "API Mug 设置"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 480, height: 320)
        setupScroll()
        rebuild()
    }

    func show() {
        NSApp.activate()   // macOS 14+：activate(ignoringOtherApps:) 已弃用
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    /// 重新以最新配置构建窗口内容
    func updateConfig(_ newConfig: AppConfig) {
        config = newConfig
        rebuild()
    }

    // MARK: - 布局

    private func setupScroll() {
        guard let content = window.contentView else { return }

        // —— 滚动内容区 ——
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        documentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = documentView
        content.addSubview(scrollView)

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stack)

        // —— 底部固定按钮栏 ——
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(bottomBar)

        let topBorder = NSBox()
        topBorder.boxType = .separator
        topBorder.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(topBorder)

        bottomButtonRow.orientation = .horizontal
        bottomButtonRow.spacing = 8
        bottomButtonRow.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(bottomButtonRow)

        let applyButton = NSButton(title: "应用", target: self, action: #selector(apply))
        applyButton.bezelStyle = .rounded
        let saveButton = NSButton(title: "保存", target: self, action: #selector(save))
        saveButton.bezelStyle = .rounded
        saveButton.keyEquivalent = "\r"
        let cancelButton = NSButton(title: "取消", target: self, action: #selector(cancel))
        cancelButton.bezelStyle = .rounded
        bottomButtonRow.addArrangedSubview(applyButton)
        bottomButtonRow.addArrangedSubview(saveButton)
        bottomButtonRow.addArrangedSubview(cancelButton)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: content.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            // 底部栏固定在窗口底部
            bottomBar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 56),

            topBorder.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            topBorder.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            topBorder.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),

            bottomButtonRow.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            bottomButtonRow.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -16),

            documentView.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            documentView.trailingAnchor.constraint(equalTo: scrollView.contentView.trailingAnchor),
            documentView.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            documentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),

            stack.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -16),
        ])
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        rowControls = []

        // —— 通用设置 ——
        stack.addArrangedSubview(makeSectionLabel("通用设置"))
        let (intervalLabel, intervalField) = makeLabeledField(label: "自动刷新间隔（分钟）", width: 80)
        intervalField.stringValue = "\(config.refreshIntervalMinutes)"
        self.intervalField = intervalField
        stack.addArrangedSubview(row(with: [intervalLabel, intervalField]))

        let (thresholdLabel, defaultThresholdField) = makeLabeledField(label: "默认低余额阈值", width: 80)
        defaultThresholdField.stringValue = String(format: "%.2f", config.defaultLowBalanceThreshold)
        self.defaultThresholdField = defaultThresholdField
        stack.addArrangedSubview(row(with: [thresholdLabel, defaultThresholdField]))

        let launchAtLoginCheck = NSButton(checkboxWithTitle: "开机自动启动", target: nil, action: nil)
        launchAtLoginCheck.state = LoginItem.isEnabled ? .on : .off
        self.launchAtLoginCheck = launchAtLoginCheck
        stack.addArrangedSubview(launchAtLoginCheck)
        stack.addArrangedSubview(makeSeparator())

        // —— 联并千行 ——
        let lbqh = config.lbqh ?? LBQHConfig(enabled: false, baseURL: LBQHConfig.defaultBaseURL,
                                             apiKey: LBQHConfig.defaultAPIKey,
                                             showInMenuBar: true, lowBalanceThreshold: 0)
        let lbqhCheck = NSButton(checkboxWithTitle: "监控联并千行余额", target: nil, action: nil)
        lbqhCheck.state = lbqh.enabled ? .on : .off
        self.lbqhCheck = lbqhCheck
        stack.addArrangedSubview(lbqhCheck)

        let lbqhURLField = NSTextField()
        lbqhURLField.stringValue = lbqh.baseURL
        lbqhURLField.translatesAutoresizingMaskIntoConstraints = false
        lbqhURLField.widthAnchor.constraint(equalToConstant: 300).isActive = true
        self.lbqhURLField = lbqhURLField
        let lbqhURLLabel = makeLabel(width: 70)
        lbqhURLLabel.stringValue = "服务地址"
        stack.addArrangedSubview(row(with: [lbqhURLLabel, lbqhURLField]))

        let lbqhKeyField = NSSecureTextField()
        lbqhKeyField.stringValue = lbqh.apiKey
        lbqhKeyField.translatesAutoresizingMaskIntoConstraints = false
        lbqhKeyField.widthAnchor.constraint(equalToConstant: 300).isActive = true
        self.lbqhKeyField = lbqhKeyField
        let lbqhKeyLabel = makeLabel(width: 70)
        lbqhKeyLabel.stringValue = "API 令牌"
        stack.addArrangedSubview(row(with: [lbqhKeyLabel, lbqhKeyField]))

        let lbqhMenuCheck = NSButton(checkboxWithTitle: "在菜单栏显示余额", target: nil, action: nil)
        lbqhMenuCheck.state = lbqh.showInMenuBar ? .on : .off
        self.lbqhMenuCheck = lbqhMenuCheck
        stack.addArrangedSubview(row(with: [makeLabel(width: 70), lbqhMenuCheck]))

        let lbqhThresholdField = NSTextField()
        lbqhThresholdField.stringValue = lbqh.lowBalanceThreshold > 0 ? String(format: "%.2f", lbqh.lowBalanceThreshold) : ""
        lbqhThresholdField.translatesAutoresizingMaskIntoConstraints = false
        lbqhThresholdField.widthAnchor.constraint(equalToConstant: 90).isActive = true
        self.lbqhThresholdField = lbqhThresholdField
        let lbqhThresholdLabel = makeLabel(width: 70)
        lbqhThresholdLabel.stringValue = "低余额阈值"
        stack.addArrangedSubview(row(with: [lbqhThresholdLabel, lbqhThresholdField]))
        stack.addArrangedSubview(makeSeparator())

        // —— 站点 ——
        stack.addArrangedSubview(makeSectionLabel("监测站点"))
        for (i, site) in config.sites.enumerated() {
            stack.addArrangedSubview(makeSiteSection(index: i, site: site))
        }

        let addButton = NSButton(title: "+ 添加站点", target: self, action: #selector(addSite))
        addButton.bezelStyle = .rounded
        stack.addArrangedSubview(addButton)
        stack.addArrangedSubview(makeSeparator())

        // —— 更新 ——
        stack.addArrangedSubview(makeSectionLabel("更新"))

        let freqLabel = makeLabel(width: 110)
        freqLabel.stringValue = "检查更新频率"
        let freqPopup = NSPopUpButton()
        freqPopup.addItems(withTitles: ["关闭", "每次启动", "每天", "每周"])
        switch config.updateCheckFrequency ?? .launch {
        case .never: freqPopup.selectItem(at: 0)
        case .launch: freqPopup.selectItem(at: 1)
        case .daily: freqPopup.selectItem(at: 2)
        case .weekly: freqPopup.selectItem(at: 3)
        }
        self.updateFreqPopup = freqPopup

        let checkButton = NSButton(title: "立即检查更新", target: self, action: #selector(checkUpdate))
        checkButton.bezelStyle = .rounded
        stack.addArrangedSubview(row(with: [freqLabel, freqPopup, checkButton]))

        updateStatusLabel.stringValue = ""
        updateStatusLabel.textColor = .secondaryLabelColor
        updateStatusLabel.font = NSFont.systemFont(ofSize: 11)
        updateStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(updateStatusLabel)
        stack.addArrangedSubview(makeSeparator())

        // —— 关于 / License ——
        stack.addArrangedSubview(makeSectionLabel("关于"))
        let aboutVersion = makeLabel(width: 110)
        aboutVersion.stringValue = "版本"
        let aboutVersionValue = makeLabel(width: 100)
        aboutVersionValue.stringValue = "v\(Updater.installedVersion())"
        aboutVersionValue.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        stack.addArrangedSubview(row(with: [aboutVersion, aboutVersionValue]))

        let aboutLicense = makeLabel(width: 110)
        aboutLicense.stringValue = "License"
        let licenseText = NSTextField(labelWithString: "MIT License — Copyright (c) 2026 ryanyang7899")
        licenseText.textColor = .secondaryLabelColor
        licenseText.font = NSFont.systemFont(ofSize: 11)
        licenseText.lineBreakMode = .byTruncatingTail
        licenseText.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(row(with: [aboutLicense, licenseText]))
        // 底部按钮已固定在窗口底部栏，不在此处
    }

    private func makeSiteSection(index: Int, site: Site) -> NSView {
        let section = NSStackView()
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 6

        section.addArrangedSubview(makeSectionLabel("站点 \(index + 1)"))

        // 名称 + 启用
        let (nameLabel, nameField) = makeLabeledField(label: "名称", width: 200)
        nameField.stringValue = site.name
        let enabledCheck = NSButton(checkboxWithTitle: "启用", target: nil, action: nil)
        enabledCheck.state = site.enabled ? .on : .off
        section.addArrangedSubview(row(with: [nameLabel, nameField, enabledCheck]))

        // URL
        let (urlLabel, urlField) = makeLabeledField(label: "URL", width: 340)
        urlField.stringValue = site.baseURL
        section.addArrangedSubview(row(with: [urlLabel, urlField]))

        // Token（密文输入）
        let tokenLabel = makeLabel()
        tokenLabel.stringValue = "Token"
        let tokenField = NSSecureTextField()
        tokenField.translatesAutoresizingMaskIntoConstraints = false
        tokenField.widthAnchor.constraint(equalToConstant: 340).isActive = true
        tokenField.stringValue = site.apiToken
        section.addArrangedSubview(row(with: [tokenLabel, tokenField]))

        // 协议类型 + 低余额阈值
        let providerLabel = makeLabel()
        providerLabel.stringValue = "类型"
        let providerPopup = NSPopUpButton()
        for p in ProviderType.allCases {
            providerPopup.addItem(withTitle: p.displayName)
        }
        if let idx = ProviderType.allCases.firstIndex(of: site.provider) {
            providerPopup.selectItem(at: idx)
        }
        providerPopup.target = self
        providerPopup.action = #selector(providerChanged(_:))
        providerPopup.tag = index
        let thresholdLabel = makeLabel()
        thresholdLabel.stringValue = "低余额阈值"
        let thresholdField = NSTextField()
        thresholdField.translatesAutoresizingMaskIntoConstraints = false
        thresholdField.widthAnchor.constraint(equalToConstant: 90).isActive = true
        thresholdField.stringValue = site.lowBalanceThreshold > 0 ? String(format: "%.2f", site.lowBalanceThreshold) : ""
        section.addArrangedSubview(row(with: [providerLabel, providerPopup, thresholdLabel, thresholdField]))

        // 菜单栏显示（本站点的余额/用量，独立勾选）
        let showLabel = makeLabel(width: 70)
        showLabel.stringValue = "菜单栏显示"
        let showBalance = NSButton(checkboxWithTitle: "余额", target: nil, action: nil)
        showBalance.state = (site.showBalanceInMenuBar ?? false) ? .on : .off
        let showToday = NSButton(checkboxWithTitle: "本日用量", target: nil, action: nil)
        showToday.state = (site.showTodayUsageInMenuBar ?? false) ? .on : .off
        let showMonth = NSButton(checkboxWithTitle: "本月用量", target: nil, action: nil)
        showMonth.state = (site.showMonthUsageInMenuBar ?? false) ? .on : .off
        section.addArrangedSubview(row(with: [showLabel, showBalance, showToday, showMonth]))

        // 删除
        let removeButton = NSButton(title: "删除此站点", target: self, action: #selector(removeSite))
        removeButton.bezelStyle = .rounded
        removeButton.tag = index
        section.addArrangedSubview(removeButton)

        rowControls.append(SiteRowControls(name: nameField, enabled: enabledCheck,
                                           url: urlField, token: tokenField,
                                           provider: providerPopup, threshold: thresholdField,
                                           showBalance: showBalance, showToday: showToday,
                                           showMonth: showMonth))
        return section
    }

    // MARK: - 小工具

    private func makeSectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.boldSystemFont(ofSize: 13)
        return label
    }

    private func makeSeparator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.translatesAutoresizingMaskIntoConstraints = false
        box.widthAnchor.constraint(greaterThanOrEqualToConstant: 400).isActive = true
        return box
    }

    private func makeLabel(width: CGFloat = 80) -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.alignment = .right
        label.translatesAutoresizingMaskIntoConstraints = false
        // 至少 width 宽，但内容更长时自动扩展，避免文字与输入框重叠
        label.widthAnchor.constraint(greaterThanOrEqualToConstant: width).isActive = true
        return label
    }

    /// 返回 (label, field)，field 宽度固定
    private func makeLabeledField(label: String, width: CGFloat) -> (NSTextField, NSTextField) {
        let l = makeLabel()
        l.stringValue = label
        let f = NSTextField()
        f.translatesAutoresizingMaskIntoConstraints = false
        f.widthAnchor.constraint(equalToConstant: width).isActive = true
        return (l, f)
    }

    private func row(with views: [NSView]) -> NSStackView {
        let r = NSStackView()
        r.orientation = .horizontal
        r.spacing = 8
        for v in views { r.addArrangedSubview(v) }
        return r
    }

    // MARK: - 数据收集

    /// 把界面字段写回 config（在保存/增删前调用，避免丢编辑）
    private func collectFields() {
        config.refreshIntervalMinutes = max(1, Int(intervalField.stringValue) ?? 30)
        config.defaultLowBalanceThreshold = Double(defaultThresholdField.stringValue) ?? config.defaultLowBalanceThreshold
        switch updateFreqPopup.indexOfSelectedItem {
        case 0: config.updateCheckFrequency = .never
        case 2: config.updateCheckFrequency = .daily
        case 3: config.updateCheckFrequency = .weekly
        default: config.updateCheckFrequency = .launch
        }
        for (i, c) in rowControls.enumerated() where i < config.sites.count {
            config.sites[i].name = c.name.stringValue.trimmingCharacters(in: .whitespaces)
            config.sites[i].enabled = c.enabled.state == .on
            config.sites[i].baseURL = c.url.stringValue.trimmingCharacters(in: .whitespaces)
            config.sites[i].apiToken = c.token.stringValue.trimmingCharacters(in: .whitespaces)
            let pIdx = c.provider.indexOfSelectedItem
            config.sites[i].provider = ProviderType.allCases[pIdx]
            config.sites[i].lowBalanceThreshold = Double(c.threshold.stringValue) ?? 0
            config.sites[i].showBalanceInMenuBar = c.showBalance.state == .on
            config.sites[i].showTodayUsageInMenuBar = c.showToday.state == .on
            config.sites[i].showMonthUsageInMenuBar = c.showMonth.state == .on
        }
        // 联并千行
        let lbqhURL = lbqhURLField.stringValue.trimmingCharacters(in: .whitespaces)
        config.lbqh = LBQHConfig(
            enabled: lbqhCheck.state == .on,
            baseURL: lbqhURL.isEmpty ? LBQHConfig.defaultBaseURL : lbqhURL,
            apiKey: lbqhKeyField.stringValue.trimmingCharacters(in: .whitespaces),
            showInMenuBar: lbqhMenuCheck.state == .on,
            lowBalanceThreshold: Double(lbqhThresholdField.stringValue) ?? 0
        )
    }

    // MARK: - 动作

    @objc private func addSite() {
        collectFields()
        config.sites.append(Site(id: UUID(), name: "新站点\(config.sites.count + 1)", enabled: true,
                                baseURL: "https://api.deepseek.com", apiToken: "",
                                provider: .deepseek, lowBalanceThreshold: 0))
        rebuild()
    }

    /// 切换协议类型时，自动填充该平台的默认 Base URL（仅在 URL 为空或还是某平台默认值时）
    @objc private func providerChanged(_ sender: Any?) {
        guard let popup = sender as? NSPopUpButton else { return }
        let idx = popup.tag
        guard idx >= 0, idx < rowControls.count else { return }
        let provider = ProviderType.allCases[popup.indexOfSelectedItem]
        let def = provider.defaultBaseURL
        let c = rowControls[idx]
        let knownDefaults = ProviderType.allCases.map { $0.defaultBaseURL }
        let current = c.url.stringValue.trimmingCharacters(in: .whitespaces)
        if current.isEmpty || knownDefaults.contains(current) {
            c.url.stringValue = def
        }
    }

    @objc private func removeSite(_ sender: Any?) {
        collectFields()
        guard let btn = sender as? NSButton, btn.tag >= 0, btn.tag < config.sites.count else { return }
        config.sites.remove(at: btn.tag)
        rebuild()
    }

    /// 应用：立即保存设置，不关闭窗口
    @objc private func apply() {
        collectFields()
        onSave?(config)
        applyLoginItemIfChanged()
    }

    /// 立即检查更新（触发后结果由 showUpdateStatus 反馈）
    @objc private func checkUpdate() {
        onCheckUpdate?()
    }

    /// 更新检查结果反馈到设置窗口
    func showUpdateStatus(_ text: String) {
        updateStatusLabel.stringValue = text
    }

    /// 保存：保存设置并关闭窗口
    @objc private func save() {
        collectFields()
        onSave?(config)
        applyLoginItemIfChanged()
        window.close()
    }

    /// 按「开机自动启动」勾选状态注册/注销登录项，并同步实际状态
    private func applyLoginItemIfChanged() {
        let wantOn = launchAtLoginCheck.state == .on
        do {
            try LoginItem.setEnabled(wantOn)
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法设置开机自启动"
            alert.informativeText = "\(error)\n可前往 系统设置 → 通用 → 登录项 手动设置。"
            alert.alertStyle = .warning
            alert.runModal()
        }
        launchAtLoginCheck.state = LoginItem.isEnabled ? .on : .off
    }

    @objc private func cancel() {
        window.close()
    }
}
