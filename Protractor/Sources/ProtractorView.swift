import Cocoa

class ProtractorView: NSView {

    // MARK: - Properties

    // 角度相关
    private var line1Angle: CGFloat = 45  // 0度线，初始45度
    private var line2Angle: CGFloat = 45  // 另一条线，初始45度

    // 拖拽状态
    private var isDraggingLine1 = false
    private var isDraggingLine2 = false
    private var isDraggingWindow = false
    private var windowDragStartPoint: NSPoint = .zero

    // 透明度相关
    var baseAlpha: CGFloat = 0.8

    // 按钮
    private var transparencyButton: NSButton!
    private var copyButton: NSButton!
    private var setAngleButton: NSButton!
    private var exitButton: NSButton!

    // 圆环参数
    private let outerRadius: CGFloat = 200
    private let innerRadius: CGFloat = 120
    private let lineLength: CGFloat = 180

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

        // 设置角度按钮
        setAngleButton = createButton(title: "📐", action: #selector(setAngleAction))
        setAngleButton.frame = NSRect(x: startX + (buttonSize + spacing) * 2, y: buttonY, width: buttonSize, height: buttonSize)
        setAngleButton.toolTip = "设置角度"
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

    // MARK: - 绘图

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }

        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        // 根据透明度决定刻度颜色：低透明度用黑色，高透明度用白色
        let scaleColor: NSColor
        let fillColor: NSColor
        let textColor: NSColor

        if baseAlpha < 0.6 {
            scaleColor = NSColor.black.withAlphaComponent(baseAlpha)
            fillColor = NSColor.black.withAlphaComponent(baseAlpha * 0.1)
            textColor = NSColor.black.withAlphaComponent(baseAlpha)
        } else {
            scaleColor = NSColor.white.withAlphaComponent(baseAlpha)
            fillColor = NSColor.white.withAlphaComponent(baseAlpha * 0.1)
            textColor = NSColor.white.withAlphaComponent(baseAlpha)
        }

        // 绘制背景圆形（半透明背景应对复杂背景）
        let bgAlpha = baseAlpha >= 0.5 ? 0.3 : baseAlpha * 0.1
        let bgColor = baseAlpha < 0.6 ? NSColor.white.withAlphaComponent(bgAlpha) : NSColor.black.withAlphaComponent(bgAlpha)
        context.setFillColor(bgColor.cgColor)
        context.addArc(center: center, radius: outerRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        context.fillPath()

        // 绘制外圈刻度（顺时针）
        drawOuterScale(context: context, center: center, scaleColor: scaleColor)

        // 绘制内圈刻度（逆时针）
        drawInnerScale(context: context, center: center, scaleColor: scaleColor)

        // 绘制刻度数字
        drawScaleNumbers(context: context, center: center, textColor: textColor)

        // 绘制线条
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

    private func drawLines(context: CGContext, center: CGPoint) {
        // 计算线条2的透明度（拖动时降低20%）
        let line2Alpha = isDraggingLine2 ? baseAlpha * 0.8 : baseAlpha

        // 绘制0度参考线（顺时针刻度的0）
        // 实际显示需要考虑旋转
        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + lineLength * cos(line1AngleRad),
            y: center.y + lineLength * sin(line1AngleRad)
        )

        context.setStrokeColor(NSColor.systemGreen.withAlphaComponent(baseAlpha).cgColor)
        context.setLineWidth(4)
        context.setLineCap(.round)
        context.move(to: center)
        context.addLine(to: line1End)
        context.strokePath()

        // 绘制线条2
        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + lineLength * cos(line2AngleRad),
            y: center.y + lineLength * sin(line2AngleRad)
        )

        context.setStrokeColor(NSColor.systemRed.withAlphaComponent(line2Alpha).cgColor)
        context.setLineWidth(4)
        context.setLineCap(.round)
        context.move(to: center)
        context.addLine(to: line2End)
        context.strokePath()

        // 绘制端点圆点
        context.setFillColor(NSColor.systemGreen.withAlphaComponent(baseAlpha).cgColor)
        context.addArc(center: line1End, radius: 6, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        context.fillPath()

        context.setFillColor(NSColor.systemRed.withAlphaComponent(line2Alpha).cgColor)
        context.addArc(center: line2End, radius: 6, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        context.fillPath()
    }

    private func drawAngleDisplay(context: CGContext, center: CGPoint) {
        // 计算两条线之间的角度
        var angle = abs(line2Angle - line1Angle)
        if angle > 180 {
            angle = 360 - angle
        }

        let text = String(format: "%.1f°", angle)

        // 根据透明度决定文字颜色
        let textColor: NSColor = baseAlpha < 0.6 ? .black : .white

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 24, weight: .bold),
            .foregroundColor: textColor
        ]

        let size = text.size(withAttributes: attributes)
        let point = CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2 - 40)

        // 绘制背景（根据背景色选择合适的背景）
        let bgColor: NSColor = baseAlpha < 0.6 ? NSColor.white.withAlphaComponent(0.8) : NSColor.black.withAlphaComponent(0.5)
        let bgRect = NSRect(
            x: point.x - 10,
            y: point.y - 5,
            width: size.width + 20,
            height: size.height + 10
        )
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

    override func mouseDown(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        // 计算指针端点位置
        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + lineLength * cos(line1AngleRad),
            y: center.y + lineLength * sin(line1AngleRad)
        )

        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + lineLength * cos(line2AngleRad),
            y: center.y + lineLength * sin(line2AngleRad)
        )

        let dist1 = sqrt(pow(location.x - line1End.x, 2) + pow(location.y - line1End.y, 2))
        let dist2 = sqrt(pow(location.x - line2End.x, 2) + pow(location.y - line2End.y, 2))

        // 点击线条区域 - 拖动线条
        if dist1 < lineHitRadius {
            isDraggingLine1 = true
            startLineDragging()
        } else if dist2 < lineHitRadius {
            isDraggingLine2 = true
            startLineDragging()
        } else {
            // 点击空白区域 - 拖动窗口，使用屏幕坐标
            isDraggingWindow = true
            windowDragStartPoint = NSEvent.mouseLocation  // 使用屏幕坐标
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
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        isDraggingWindow = false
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

        // 检查是否悬停在线条端点上（扩大吸附区域）
        let line1AngleRad = (line1Angle - 90) * .pi / 180
        let line1End = CGPoint(
            x: center.x + lineLength * cos(line1AngleRad),
            y: center.y + lineLength * sin(line1AngleRad)
        )

        let line2AngleRad = (line2Angle - 90) * .pi / 180
        let line2End = CGPoint(
            x: center.x + lineLength * cos(line2AngleRad),
            y: center.y + lineLength * sin(line2AngleRad)
        )

        let dist1 = sqrt(pow(location.x - line1End.x, 2) + pow(location.y - line1End.y, 2))
        let dist2 = sqrt(pow(location.x - line2End.x, 2) + pow(location.y - line2End.y, 2))

        if dist1 < lineHitRadius || dist2 < lineHitRadius {
            NSCursor.openHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }
}