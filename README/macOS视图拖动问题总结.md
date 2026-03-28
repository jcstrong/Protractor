# macOS 视图拖动问题总结

## 问题描述

在 macOS 无边框透明窗口中，需要实现两种拖动功能：
1. **线条拖动**：点击线条端点区域时，只旋转线条
2. **窗口拖动**：点击空白区域时，移动整个窗口

## 问题原因

### 1. isMovableByWindowBackground 的冲突

`isMovableByWindowBackground = true` 会让窗口响应鼠标拖动事件，导致：
- 点击线条时，窗口也跟着移动
- 线条拖动和窗口拖动互相干扰

### 2. 窗口坐标抖动问题

如果使用 `event.locationInWindow` 计算窗口移动：
- 窗口本身在移动
- 窗口坐标会不断变化
- 导致窗口剧烈抖动

## 解决方案

### 关键代码

#### 1. AppDelegate.swift - 禁用窗口自动移动

```swift
window.isMovableByWindowBackground = false  // 完全由视图控制移动
```

#### 2. ProtractorView.swift - 定义拖动状态

```swift
// 拖拽状态
private var isDraggingLine1 = false
private var isDraggingLine2 = false
private var isDraggingWindow = false
private var windowDragStartPoint: NSPoint = .zero
```

#### 3. ProtractorView.swift - mouseDown 处理

```swift
override func mouseDown(with event: NSEvent) {
    let location = convert(event.locationInWindow, from: nil)
    let center = CGPoint(x: bounds.midX, y: bounds.midY)

    // 计算线条端点位置
    let line1AngleRad = (line1Angle - 90) * .pi / 180
    let line1End = CGPoint(
        x: center.x + lineLength * cos(line1AngleRad),
        y: center.y + lineLength * sin(line1AngleRad)
    )
    // ... 计算 line2End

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
```

#### 4. ProtractorView.swift - 线条拖动监控

```swift
private func startLineDragging() {
    stopDragging()

    // 使用本地监控器消费所有鼠标事件
    localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
        guard let self = self else { return event }

        if self.isDraggingLine1 || self.isDraggingLine2 {
            switch event.type {
            case .leftMouseDragged:
                self.handleLineDragged(event)
                return nil  // 消费事件，阻止传递给窗口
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
```

#### 5. ProtractorView.swift - 窗口拖动处理

```swift
override func mouseDragged(with event: NSEvent) {
    if isDraggingWindow {
        guard let window = self.window else { return }

        // 使用屏幕坐标计算移动，避免窗口抖动
        let currentPoint = NSEvent.mouseLocation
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
```

#### 6. ProtractorView.swift - 鼠标释放

```swift
override func mouseUp(with event: NSEvent) {
    isDraggingWindow = false
}

private func handleLineMouseUp(_ event: NSEvent) {
    isDraggingLine1 = false
    isDraggingLine2 = false
    stopDragging()
}
```

## 核心要点

1. **禁用 isMovableByWindowBackground**：让视图完全控制拖动行为
2. **使用屏幕坐标**：`NSEvent.mouseLocation` 返回屏幕坐标，不受窗口移动影响
3. **线条拖动优先级最高**：点击线条区域时只旋转线条，不移动窗口
4. **消费事件**：使用 `NSEvent.addLocalMonitorForEvents` 返回 `nil` 消费事件，阻止传递给窗口

## 交互优先级

1. **线条区域点击** → 旋转线条
2. **按钮点击** → NSButton 处理
3. **空白区域点击** → 移动窗口





核心总结
问题原因：

isMovableByWindowBackground = true 让窗口响应拖动，导致点击线条时窗口也移动
使用 event.locationInWindow 计算窗口移动时，窗口坐标变化导致抖动
解决方案：

禁用 isMovableByWindowBackground，由视图完全控制
使用 NSEvent.mouseLocation（屏幕坐标）计算窗口移动
线条拖动用 addLocalMonitorForEvents 消费事件，阻止传递给窗口