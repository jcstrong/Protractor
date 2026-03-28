import Cocoa

class ProtractorView: NSView {

    // MARK: - Properties

    // 角度相关
    private var line1Angle: CGFloat = 45  // 绿色指针，初始45度
    private var line2Angle: CGFloat = 90  // 红色指针，初始90度

    // 拖拽状态
    private var isDraggingLine1 = false
    private var isDraggingLine2 = false
    private var isDraggingWindow = false
    private var windowDragStartPoint: NSPoint = .zero

    // 透明度相关
    var baseAlpha: CGFloat = 0.9  // 初始透明度，与循环数组一致

    // 双击/三击检测
    private var lastClickTime: Date = Date.distantPast
    private var lastClickLine: Int = -1  // 0=line1绿, 1=line2红
    private var clickCountInSequence: Int = 0
    private var line1ExtendLevel: Int = 0  // 0=1x, 1=1.5x, 2=2x
    private var line2ExtendLevel: Int = 0
    private let normalLineLength: CGFloat = 180
    private let extendMultipliers: [CGFloat] = [1.0, 1.5, 2.0]  // 延长倍数循环

    // 圆盘旋转角度（仅影响刻度绘制，不影响指针）
    private var diskRotation: CGFloat = 0  // 0, 90, 180, 270

    // 按钮
    private var transparencyButton: NSButton!
    private var copyButton: NSButton!
    private var setAngleButton: NSButton!
    private var exitButton: NSButton!

    // 圆环参数
    private let outerRadius: CGFloat = 200
    private let innerRadius: CGFloat = 120
    private let lineLength: CGFloat = 180

    // 角度显示区域（用于点击检测）
    private var angleDisplayRect: NSRect = .zero

    // 键盘监控
    private var keyMonitor: Any?

    // MARK: - Initialization

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    // 让视图成为第一响应者
    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool { true }

    private func setupView() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        // 成为第一响应者
        window?.makeFirstResponder(self)

        // 添加按钮
        setupButtons()

        // 添加追踪区域用于拖拽
        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
    }

    // MARK: - 按钮设置

    private func setupButtons() {
        let buttonSize: CGFloat = 30  // 调小按钮尺寸
        let spacing: CGFloat = 10
        let totalWidth = buttonSize * 4 + spacing * 3
        let startX = (bounds.width - totalWidth) / 2
        let buttonY: CGFloat = bounds.midY + 20  // 移到圆盘中央偏上

        // 透明度按钮
        transparencyButton = createButton(title: "🔲", action: #selector(transparencyAction))
        transparencyButton.frame = NSRect(x: startX, y: buttonY, width: buttonSize, height: buttonSize)
        transparencyButton.toolTip = "设置透明度"
        addSubview(transparencyButton)

        // 复制按钮
        copyButton = createButton(title: "📋", action: #selector(copyAction))
        copyButton.frame = NSRect(x: startX + buttonSize + spacing, y: buttonY, width: buttonSize, height: buttonSize)
        copyButton.toolTip = "复制当前读数"
        addSubview(copyButton)

        // 旋转按钮
        setAngleButton = createButton(title: "🔄", action: #selector(rotateAction))
        setAngleButton.frame = NSRect(x: startX + (buttonSize + spacing) * 2, y: buttonY, width: buttonSize, height: buttonSize)
        setAngleButton.toolTip = "旋转圆盘（逆时针90°）"
        addSubview(setAngleButton)

        // 退出按钮
        exitButton = createButton(title: "✕", action: #selector(exitAction))
        exitButton.frame = NSRect(x: startX + (buttonSize + spacing) * 3, y: buttonY, width: buttonSize, height: buttonSize)
        exitButton.toolTip = "退出应用"
        addSubview(exitButton)
    }

    private func createButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(frame: .zero)
        button.title = title
        button.bezelStyle = .inline  // 使用更小的边框样式
        button.isBordered = false
        button.target = self
        button.action = action
        button.wantsLayer = true
        button.layer?.cornerRadius = 5  // 调小圆角
        button.font = NSFont.systemFont(ofSize: 12)  // 调小字体
        return button
    }

    private func updateButtonColors() {
        let bgColor: NSColor = baseAlpha < 0.6 ? NSColor.black.withAlphaComponent(0.2) : NSColor.white.withAlphaComponent(0.2)
        [transparencyButton, copyButton, setAngleButton, exitButton].forEach {
            $0?.layer?.backgroundColor = bgColor.cgColor
        }
    }

    // MARK: - 按钮动作

    @objc private func transparencyAction() {
        // 循环调整透明度: 0.3 -> 0.5 -> 0.7 -> 0.9 -> 1.0 -> 0.3
        // 0.5和0.7增加半透明背景层应对复杂背景
        let alphas: [CGFloat] = [0.3, 0.5, 0.7, 0.9, 1.0]
        if let currentIndex = alphas.firstIndex(of: baseAlpha) {
            let nextIndex = (currentIndex + 1) % alphas.count
            baseAlpha = alphas[nextIndex]
        } else {
            baseAlpha = 0.5
        }
        updateButtonColors()
        needsDisplay = true
    }

    @objc private func copyAction() {
        // 计算两条线之间的角度
        var angle = abs(line2Angle - line1Angle)
        if angle > 180 {
            angle = 360 - angle
        }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(String(format: "%.1f°", angle), forType: .string)

        // 视觉反馈
        showCopyFeedback()
    }

    private func showCopyFeedback() {
        let label = NSTextField(labelWithString: "已复制!")
        label.font = NSFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .white
        label.backgroundColor = NSColor.black.withAlphaComponent(0.7)
        label.isBezeled = false
        label.isEditable = false
        label.sizeToFit()
        label.frame.origin = CGPoint(x: (bounds.width - label.frame.width) / 2, y: bounds.height / 2)
        label.wantsLayer = true
        label.layer?.cornerRadius = 5

        addSubview(label)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            label.removeFromSuperview()
        }
    }

    @objc private func setAngleAction() {
        // 计算当前夹角
        var currentAngle = abs(line2Angle - line1Angle)
        if currentAngle > 180 {
            currentAngle = 360 - currentAngle
        }

        // 显示输入对话框
        let alert = NSAlert()
        alert.messageText = "设置夹角"
        alert.informativeText = "输入红绿两条线的夹角值:\n例如: 45"
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        input.stringValue = String(format: "%.0f", currentAngle)
        alert.accessoryView = input

        if alert.runModal() == .alertFirstButtonReturn {
            if let angle = Double(input.stringValue.trimmingCharacters(in: .whitespaces)) {
                // 红色(line2)不动，移动绿色(line1)
                // 绿色 = 红色 - 夹角 或 红色 + 夹角
                let clampedAngle = min(max(angle, 0), 180)
                line1Angle = line2Angle - CGFloat(clampedAngle)
                if line1Angle < 0 {
                    line1Angle += 360
                }
                needsDisplay = true
            }
        }
    }

    @objc private func exitAction() {
        NSApp.terminate(nil)
    }

    @objc private func rotateAction() {
        // 逆时针旋转90度（仅圆盘刻度，指针不动）
        diskRotation -= 90
        if diskRotation < 0 { diskRotation += 360 }
        needsDisplay = true
    }

    // MARK: - 绘图

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        // 根据透明度决定刻度颜色：低透明度用黑色，高透明度用白色
        let scaleColor: NSColor
        let fillColor: NSColor
        let textColor: NSColor

        if baseAlpha < 1.0 {
            // 半透明状态：根据baseAlpha决定颜色
            if baseAlpha < 0.6 {
                scaleColor = NSColor.black.withAlphaComponent(baseAlpha)
                fillColor = NSColor.black.withAlphaComponent(baseAlpha * 0.1)
                textColor = NSColor.black.withAlphaComponent(baseAlpha)
            } else {
                scaleColor = NSColor.white.withAlphaComponent(baseAlpha)
                fillColor = NSColor.white.withAlphaComponent(baseAlpha * 0.1)
                textColor = NSColor.white.withAlphaComponent(baseAlpha)
            }
            // 半透明背景
            let bgAlpha = baseAlpha >= 0.5 ? 0.3 : baseAlpha * 0.1
            let bgColor = baseAlpha < 0.6 ? NSColor.white.withAlphaComponent(bgAlpha) : NSColor.black.withAlphaComponent(bgAlpha)
            context.setFillColor(bgColor.cgColor)
            context.addArc(center: center, radius: outerRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            context.fillPath()
        } else {
            // baseAlpha == 1.0：灰白色不透明背景，黑色刻度
            scaleColor = NSColor.black
            fillColor = NSColor.black.withAlphaComponent(0.1)
            textColor = NSColor.black
            let bgColor = NSColor(white: 0.95, alpha: 1.0)
            context.setFillColor(bgColor.cgColor)
            context.addArc(center: center, radius: outerRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            context.fillPath()
        }

        // 绘制刻度（应用圆盘旋转）
        if diskRotation != 0 {
            context.saveGState()
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: diskRotation * .pi / 180)
            context.translateBy(x: -center.x, y: -center.y)
            // 刻度线旋转
            drawOuterScale(context: context, center: center, scaleColor: scaleColor)
            drawInnerScale(context: context, center: center, scaleColor: scaleColor)
            context.restoreGState()
            // 刻度数字保持水平，但位置跟随旋转后的刻度
            drawScaleNumbersWithRotation(context: context, center: center, textColor: textColor, rotation: diskRotation)
        } else {
            drawOuterScale(context: context, center: center, scaleColor: scaleColor)
            drawInnerScale(context: context, center: center, scaleColor: scaleColor)
            drawScaleNumbers(context: context, center: center, textColor: textColor)
        }

        // 绘制线条（指针不旋转）
        drawLines(context: context, center: center)

        // 显示角度
        drawAngleDisplay(context: context, center: center)
    }

    private func drawOuterScale(context: CGContext, center: CGPoint, scaleColor: NSColor) {
        context.setStrokeColor(scaleColor.cgColor)
        context.setLineWidth(2)

        for i in 0..<360 {
            let angle = CGFloat(i) * .pi / 180 - .pi / 2
            let startPoint = CGPoint(
                x: center.x + (outerRadius - 10) * cos(angle),
                y: center.y + (outerRadius - 10) * sin(angle)
            )
            let endPoint: CGPoint

            if i % 10 == 0 {
                endPoint = CGPoint(
                    x: center.x + (outerRadius - 25) * cos(angle),
                    y: center.y + (outerRadius - 25) * sin(angle)
                )
            } else if i % 5 == 0 {
                endPoint = CGPoint(
                    x: center.x + (outerRadius - 18) * cos(angle),
                    y: center.y + (outerRadius - 18) * sin(angle)
                )
            } else {
                endPoint = CGPoint(
                    x: center.x + (outerRadius - 14) * cos(angle),
                    y: center.y + (outerRadius - 14) * sin(angle)
                )
            }

            context.move(to: startPoint)
            context.addLine(to: endPoint)
            context.strokePath()
        }
    }

    private func drawInnerScale(context: CGContext, center: CGPoint, scaleColor: NSColor) {
        context.setStrokeColor(scaleColor.withAlphaComponent(0.7).cgColor)
        context.setLineWidth(1.5)

        for i in 0..<360 {
            // 逆时针，所以用负角度
            let angle = -CGFloat(i) * .pi / 180 - .pi / 2
            let startPoint = CGPoint(
                x: center.x + innerRadius * cos(angle),
                y: center.y + innerRadius * sin(angle)
            )
            let endPoint: CGPoint

            if i % 10 == 0 {
                endPoint = CGPoint(
                    x: center.x + (innerRadius + 12) * cos(angle),
                    y: center.y + (innerRadius + 12) * sin(angle)
                )
            } else if i % 5 == 0 {
                endPoint = CGPoint(
                    x: center.x + (innerRadius + 6) * cos(angle),
                    y: center.y + (innerRadius + 6) * sin(angle)
                )
            } else {
                endPoint = CGPoint(
                    x: center.x + (innerRadius + 3) * cos(angle),
                    y: center.y + (innerRadius + 3) * sin(angle)
                )
            }

            context.move(to: startPoint)
            context.addLine(to: endPoint)
            context.strokePath()
        }
    }

    private func drawScaleNumbers(context: CGContext, center: CGPoint, textColor: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: textColor
        ]

        // 外圈数字（顺时针）
        for i in stride(from: 0, to: 360, by: 30) {
            let angle = CGFloat(i) * .pi / 180 - .pi / 2
            let text = "\(i)"
            let size = text.size(withAttributes: attributes)
            let point = CGPoint(
                x: center.x + (outerRadius - 40) * cos(angle) - size.width / 2,
                y: center.y + (outerRadius - 40) * sin(angle) - size.height / 2
            )
            text.draw(at: point, withAttributes: attributes)
        }

        // 内圈数字（逆时针）
        for i in stride(from: 0, to: 360, by: 30) {
            let angle = -CGFloat(i) * .pi / 180 - .pi / 2
            let text = "\(i)"
            let size = text.size(withAttributes: attributes)
            let point = CGPoint(
                x: center.x + (innerRadius + 18) * cos(angle) - size.width / 2,
                y: center.y + (innerRadius + 18) * sin(angle) - size.height / 2
            )
            text.draw(at: point, withAttributes: attributes)
        }
    }

    // 刻度数字保持水平，但位置跟随旋转后的刻度
    private func drawScaleNumbersWithRotation(context: CGContext, center: CGPoint, textColor: NSColor, rotation: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: textColor
        ]

        // 外圈数字（顺时针）- 位置跟随旋转
        // 原始公式: angle = i * pi/180 - pi/2  (i=0在6点钟位置)
        // 旋转r度后: mark i 移动到位置 (i + r)
        // 新角度: (i + r) * pi/180 - pi/2
        for i in stride(from: 0, to: 360, by: 30) {
            let angle = (CGFloat(i) + rotation) * .pi / 180 - .pi / 2
            let text = "\(i)"
            let size = text.size(withAttributes: attributes)
            let point = CGPoint(
                x: center.x + (outerRadius - 40) * cos(angle) - size.width / 2,
                y: center.y + (outerRadius - 40) * sin(angle) - size.height / 2
            )
            text.draw(at: point, withAttributes: attributes)
        }

        // 内圈数字（逆时针）- 位置跟随旋转
        // 原始公式: angle = -i * pi/180 - pi/2
        // 旋转r度后: mark i 移动到位置 (i + r)（反向）
        // 新角度: -(i + r) * pi/180 - pi/2
        for i in stride(from: 0, to: 360, by: 30) {
            let angle = -(CGFloat(i) + rotation) * .pi / 180 - .pi / 2
            let text = "\(i)"
            let size = text.size(withAttributes: attributes)
            let point = CGPoint(
                x: center.x + (innerRadius + 18) * cos(angle) - size.width / 2,
                y: center.y + (innerRadius + 18) * sin(angle) - size.height / 2
            )
            text.draw(at: point, withAttributes: attributes)
        }
    }

    private func drawLines(context: CGContext, center: CGPoint) {
        // 计算线条2的透明度（拖动时降低20%）
        let line2Alpha = isDraggingLine2 ? baseAlpha * 0.8 : baseAlpha

        // 绘制圆心十字（始终最白或最黑，不透明度为1.0）
        let crossSize: CGFloat = 10
        let crossColor: NSColor = baseAlpha < 0.6 ? NSColor.black : NSColor.white
        context.setStrokeColor(crossColor.cgColor)
        context.setLineWidth(1)
        context.move(to: CGPoint(x: center.x - crossSize, y: center.y))
        context.addLine(to: CGPoint(x: center.x + crossSize, y: center.y))
        context.move(to: CGPoint(x: center.x, y: center.y - crossSize))
        context.addLine(to: CGPoint(x: center.x, y: center.y + crossSize))
        context.strokePath()

        // 绘制0度参考线（顺时针刻度的0）
        // 实际显示需要考虑旋转
        let currentLength1 = normalLineLength * extendMultipliers[line1ExtendLevel]
        let currentLength2 = normalLineLength * extendMultipliers[line2ExtendLevel]

        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + currentLength1 * cos(line1AngleRad),
            y: center.y + currentLength1 * sin(line1AngleRad)
        )

        context.setStrokeColor(NSColor.systemGreen.withAlphaComponent(baseAlpha).cgColor)
        context.setLineWidth(2)
        context.setLineCap(.round)
        context.move(to: center)
        context.addLine(to: line1End)
        context.strokePath()

        // 绘制线条2
        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + currentLength2 * cos(line2AngleRad),
            y: center.y + currentLength2 * sin(line2AngleRad)
        )

        context.setStrokeColor(NSColor.systemRed.withAlphaComponent(line2Alpha).cgColor)
        context.setLineWidth(2)
        context.setLineCap(.round)
        context.move(to: center)
        context.addLine(to: line2End)
        context.strokePath()
    }

    private func drawAngleDisplay(context: CGContext, center: CGPoint) {
        // 计算两条线之间的角度
        var angle = abs(line2Angle - line1Angle)
        if angle > 180 {
            angle = 360 - angle
        }

        let text = String(format: "%.1f°", angle)

        // 根据透明度决定文字颜色：1.0用黑色，其他根据阈值判断
        let textColor: NSColor = baseAlpha < 1.0 ? (baseAlpha < 0.6 ? .black : .white) : .black

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 24, weight: .bold),
            .foregroundColor: textColor
        ]

        let size = text.size(withAttributes: attributes)
        let point = CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2 - 40)

        // 绘制背景（根据背景色选择合适的背景）
        let bgColor: NSColor = baseAlpha < 1.0 ? (baseAlpha < 0.6 ? NSColor.white.withAlphaComponent(0.8) : NSColor.black.withAlphaComponent(0.5)) : NSColor.black.withAlphaComponent(0.5)
        let bgRect = NSRect(
            x: point.x - 10,
            y: point.y - 5,
            width: size.width + 20,
            height: size.height + 10
        )
        // 保存角度显示区域用于点击检测
        angleDisplayRect = bgRect
        context.setFillColor(bgColor.cgColor)
        let path = CGPath(roundedRect: bgRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
        context.addPath(path)
        context.fillPath()

        text.draw(at: point, withAttributes: attributes)

        // 显示两条线的具体角度
        let lineAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: textColor.withAlphaComponent(0.8)
        ]

        let line1Text = String(format: "绿: %.0f°", line1Angle)
        let line2Text = String(format: "红: %.0f°", line2Angle)

        line1Text.draw(at: CGPoint(x: center.x - 100, y: center.y + 50), withAttributes: lineAttributes)
        line2Text.draw(at: CGPoint(x: center.x + 30, y: center.y + 50), withAttributes: lineAttributes)
    }

    // MARK: - 鼠标事件

    private let lineHitRadius: CGFloat = 40
    private var globalMonitor: Any?
    private var localMonitor: Any?

    // MARK: - 工具函数

    private func distanceToLineSegment(point: CGPoint, lineStart: CGPoint, lineEnd: CGPoint) -> CGFloat {
        let dx = lineEnd.x - lineStart.x
        let dy = lineEnd.y - lineStart.y
        let lengthSquared = dx * dx + dy * dy

        if lengthSquared == 0 {
            return sqrt(pow(point.x - lineStart.x, 2) + pow(point.y - lineStart.y, 2))
        }

        var t = ((point.x - lineStart.x) * dx + (point.y - lineStart.y) * dy) / lengthSquared
        t = max(0, min(1, t))

        let projection = CGPoint(
            x: lineStart.x + t * dx,
            y: lineStart.y + t * dy
        )

        return sqrt(pow(point.x - projection.x, 2) + pow(point.y - projection.y, 2))
    }

    // MARK: - 鼠标事件

    // MARK: - 键盘事件

    private func startKeyMonitoring() {
        if keyMonitor != nil { return }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, self.window?.isKeyWindow == true else { return event }

            let moveAmount: CGFloat = 1
            var handled = true

            switch event.keyCode {
            case 0x00, 0x7B:  // A 或 左箭头
                self.window?.setFrameOrigin(CGPoint(x: self.window!.frame.origin.x - moveAmount, y: self.window!.frame.origin.y))
            case 0x01, 0x7D:  // S 或 下箭头
                self.window?.setFrameOrigin(CGPoint(x: self.window!.frame.origin.x, y: self.window!.frame.origin.y - moveAmount))
            case 0x02, 0x7C:  // D 或 右箭头
                self.window?.setFrameOrigin(CGPoint(x: self.window!.frame.origin.x + moveAmount, y: self.window!.frame.origin.y))
            case 0x0D, 0x7E:  // W 或 上箭头
                self.window?.setFrameOrigin(CGPoint(x: self.window!.frame.origin.x, y: self.window!.frame.origin.y + moveAmount))
            default:
                handled = false
            }

            return handled ? nil : event
        }
    }

    private func stopKeyMonitoring() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    override func keyDown(with event: NSEvent) {
        startKeyMonitoring()
    }

    override func mouseDown(with event: NSEvent) {
        // 确保视图成为第一响应者以接收键盘事件
        window?.makeFirstResponder(self)

        // 启动键盘监控
        startKeyMonitoring()

        let location = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        // 优先检查是否点击了角度显示区域（优先级最高）
        if angleDisplayRect.contains(location) {
            setAngleAction()
            return
        }

        // 获取当前使用的线条长度
        let currentLineLength1 = normalLineLength * extendMultipliers[line1ExtendLevel]
        let currentLineLength2 = normalLineLength * extendMultipliers[line2ExtendLevel]

        // 计算指针端点位置
        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + currentLineLength1 * cos(line1AngleRad),
            y: center.y + currentLineLength1 * sin(line1AngleRad)
        )

        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + currentLineLength2 * cos(line2AngleRad),
            y: center.y + currentLineLength2 * sin(line2AngleRad)
        )

        // 计算到线段的垂直距离（整条线都可拖动）
        let dist1 = distanceToLineSegment(point: location, lineStart: center, lineEnd: line1End)
        let dist2 = distanceToLineSegment(point: location, lineStart: center, lineEnd: line2End)

        // 判断点击的是哪条线
        let clickedLine: Int
        if dist1 < lineHitRadius {
            clickedLine = 0  // line1绿
        } else if dist2 < lineHitRadius {
            clickedLine = 1  // line2红
        } else {
            clickedLine = -1  // 空白区域
        }

        // 双击检测：300ms内的连续点击算作序列
        let now = Date()
        if clickedLine == lastClickLine && now.timeIntervalSince(lastClickTime) < 0.3 {
            clickCountInSequence += 1
        } else {
            clickCountInSequence = 1
            lastClickLine = clickedLine
        }
        lastClickTime = now

        // 点击线条区域
        if clickedLine == 0 || clickedLine == 1 {
            // 双击 → 循环延长倍数：1x -> 1.5x -> 2x -> 1x
            if clickCountInSequence == 2 {
                if clickedLine == 0 {
                    line1ExtendLevel = (line1ExtendLevel + 1) % extendMultipliers.count
                } else {
                    line2ExtendLevel = (line2ExtendLevel + 1) % extendMultipliers.count
                }
                clickCountInSequence = 0
                needsDisplay = true
                return
            }

            // 单击 → 开始拖动
            if clickedLine == 0 {
                isDraggingLine1 = true
                startLineDragging()
            } else {
                isDraggingLine2 = true
                startLineDragging()
            }
        } else {
            // 空白区域点击
            // 双击刻线：双击0刻度线红色指针归零，双击其他刻度线绿色指针指向对应刻度
            if clickCountInSequence == 2 {
                // 计算点击位置对应的角度
                let dx = location.x - center.x
                let dy = location.y - center.y
                var clickAngle = atan2(dy, dx) * 180 / .pi + 90
                if clickAngle < 0 { clickAngle += 360 }

                // 检测是否点击在外圈刻度附近（在外圈半径附近）
                let distFromCenter = sqrt(dx * dx + dy * dy)
                let scaleHitRange: CGFloat = 30  // 刻度检测范围

                if distFromCenter > outerRadius - scaleHitRange && distFromCenter < outerRadius + scaleHitRange {
                    // 点击在外圈刻度附近，检测是否接近30度倍数的刻度
                    let targetAngles: [CGFloat] = [0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330]
                    for target in targetAngles {
                        if abs(clickAngle - target) < 15 || abs(clickAngle - target - 360) < 15 || abs(clickAngle - target + 360) < 15 {
                            if target == 0 {
                                line2Angle = 0  // 双击0刻度线，红色归零
                            } else {
                                line1Angle = target  // 双击其他刻度线，绿色指向对应刻度
                            }
                            clickCountInSequence = 0
                            needsDisplay = true
                            return
                        }
                    }
                }
                clickCountInSequence = 0
            }

            // 点击空白区域 - 拖动窗口，使用屏幕坐标
            isDraggingWindow = true
            windowDragStartPoint = NSEvent.mouseLocation  // 使用屏幕坐标

            // 提升窗口级别以允许超出屏幕边界（绕过菜单栏约束）
            window?.level = .screenSaver
            window?.makeKeyAndOrderFront(nil)
        }
    }

    private func startLineDragging() {
        stopDragging()

        // 使用本地监控器消费所有鼠标事件
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
            guard let self = self else { return event }

            if self.isDraggingLine1 || self.isDraggingLine2 {
                switch event.type {
                case .leftMouseDragged:
                    self.handleLineDragged(event)
                    return nil
                case .leftMouseUp:
                    self.handleLineMouseUp(event)
                    return nil
                default:
                    return nil
                }
            }
            return event
        }
    }

    private func stopDragging() {
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
    }

    private func handleLineDragged(_ event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        let dx = location.x - center.x
        let dy = location.y - center.y
        var angle = atan2(dy, dx) * 180 / .pi + 90
        if angle < 0 { angle += 360 }

        if isDraggingLine1 {
            line1Angle = angle
        } else if isDraggingLine2 {
            line2Angle = angle
        }
        needsDisplay = true
    }

    private func handleLineMouseUp(_ event: NSEvent) {
        isDraggingLine1 = false
        isDraggingLine2 = false
        stopDragging()

        // 不再自动调整窗口位置，允许指针超出屏幕边界

        needsDisplay = true
    }

    // 锚点吸附：当指针延长超出边界时，自动调整窗口位置使指针始终可见
    private func adjustWindowForPointerVisibility() {
        guard let window = window else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let currentLineLength1 = normalLineLength * extendMultipliers[line1ExtendLevel]
        let currentLineLength2 = normalLineLength * extendMultipliers[line2ExtendLevel]

        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + currentLineLength1 * cos(line1AngleRad),
            y: center.y + currentLineLength1 * sin(line1AngleRad)
        )

        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + currentLineLength2 * cos(line2AngleRad),
            y: center.y + currentLineLength2 * sin(line2AngleRad)
        )

        // 检查两个端点到屏幕边缘的距离，取最小值
        let screenFrame = NSScreen.main?.visibleFrame ?? window.screen?.visibleFrame ?? window.frame
        var windowFrame = window.frame

        // 将端点转换为屏幕坐标
        let line1ScreenEnd = CGPoint(
            x: windowFrame.origin.x + line1End.x,
            y: windowFrame.origin.y + line1End.y
        )
        let line2ScreenEnd = CGPoint(
            x: windowFrame.origin.x + line2End.x,
            y: windowFrame.origin.y + line2End.y
        )

        let padding: CGFloat = 20  // 端点需要保持在这个padding范围内可见

        // 计算需要的调整量
        var adjustX: CGFloat = 0
        var adjustY: CGFloat = 0

        // 检查line1端点
        if line1ScreenEnd.x > screenFrame.maxX - padding {
            adjustX = screenFrame.maxX - padding - line1ScreenEnd.x
        } else if line1ScreenEnd.x < screenFrame.minX + padding {
            adjustX = screenFrame.minX + padding - line1ScreenEnd.x
        }
        if line1ScreenEnd.y > screenFrame.maxY - padding {
            adjustY = screenFrame.maxY - padding - line1ScreenEnd.y
        } else if line1ScreenEnd.y < screenFrame.minY + padding {
            adjustY = screenFrame.minY + padding - line1ScreenEnd.y
        }

        // 检查line2端点
        if line2ScreenEnd.x > screenFrame.maxX - padding {
            let adj = screenFrame.maxX - padding - line2ScreenEnd.x
            if abs(adj) > abs(adjustX) { adjustX = adj }
        } else if line2ScreenEnd.x < screenFrame.minX + padding {
            let adj = screenFrame.minX + padding - line2ScreenEnd.x
            if abs(adj) > abs(adjustX) { adjustX = adj }
        }
        if line2ScreenEnd.y > screenFrame.maxY - padding {
            let adj = screenFrame.maxY - padding - line2ScreenEnd.y
            if abs(adj) > abs(adjustY) { adjustY = adj }
        } else if line2ScreenEnd.y < screenFrame.minY + padding {
            let adj = screenFrame.minY + padding - line2ScreenEnd.y
            if abs(adj) > abs(adjustY) { adjustY = adj }
        }

        // 应用调整
        if adjustX != 0 || adjustY != 0 {
            windowFrame.origin.x += adjustX
            windowFrame.origin.y += adjustY
            window.setFrame(windowFrame, display: true, animate: true)
        }
    }

    override func mouseUp(with event: NSEvent) {
        isDraggingWindow = false

        // 恢复窗口级别
        window?.level = .floating
    }

    override func mouseDragged(with event: NSEvent) {
        // 处理窗口拖动，使用屏幕坐标
        if isDraggingWindow {
            guard let window = window else { return }
            let currentPoint = NSEvent.mouseLocation  // 使用屏幕坐标
            let deltaX = currentPoint.x - windowDragStartPoint.x
            let deltaY = currentPoint.y - windowDragStartPoint.y
            let newOrigin = CGPoint(
                x: window.frame.origin.x + deltaX,
                y: window.frame.origin.y + deltaY
            )
            window.setFrameOrigin(newOrigin)
            windowDragStartPoint = currentPoint
        }
    }

    override func mouseMoved(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        // 获取当前使用的线条长度
        let currentLineLength1 = normalLineLength * extendMultipliers[line1ExtendLevel]
        let currentLineLength2 = normalLineLength * extendMultipliers[line2ExtendLevel]

        // 计算指针端点位置
        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + currentLineLength1 * cos(line1AngleRad),
            y: center.y + currentLineLength1 * sin(line1AngleRad)
        )

        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + currentLineLength2 * cos(line2AngleRad),
            y: center.y + currentLineLength2 * sin(line2AngleRad)
        )

        // 计算到线段的垂直距离（整条线都显示手型）
        let dist1 = distanceToLineSegment(point: location, lineStart: center, lineEnd: line1End)
        let dist2 = distanceToLineSegment(point: location, lineStart: center, lineEnd: line2End)

        if dist1 < lineHitRadius || dist2 < lineHitRadius {
            NSCursor.openHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }
}