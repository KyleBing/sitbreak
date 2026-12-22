import CoreGraphics
import Foundation

/// 读取键鼠空闲，以及最近一次键盘输入或鼠标点按。
enum IdleMonitor {
    static func seconds() -> TimeInterval {
        let anyEvent = CGEventType(rawValue: UInt32.max)!
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
    }

    /// 恢复工作只认键盘输入或鼠标点按，单纯移动鼠标不算。
    static func secondsSinceWorkInput() -> TimeInterval {
        let types: [CGEventType] = [
            .keyDown,
            .flagsChanged,
            .leftMouseDown,
            .rightMouseDown,
            .otherMouseDown
        ]
        return types
            .map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }
            .min() ?? .infinity
    }
}
