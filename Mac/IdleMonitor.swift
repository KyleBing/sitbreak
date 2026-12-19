import CoreGraphics
import Foundation

/// 读取最近一次键鼠操作距现在的秒数，用来判断人是否还在电脑前。
enum IdleMonitor {
    static func seconds() -> TimeInterval {
        let anyEvent = CGEventType(rawValue: UInt32.max)!
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyEvent)
    }
}
