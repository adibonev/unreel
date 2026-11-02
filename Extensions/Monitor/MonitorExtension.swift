import DeviceActivity
import Foundation

// Phase 4b: notices real use of the Instagram app and shields it (the rule is in Penalty).
class MonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        Penalty.countDidStart()
        Penalty.log("monitor: interval started")
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        Penalty.log("monitor: interval ended")
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard let minute = Penalty.minute(of: event) else { return }
        Penalty.reached(minute: minute)
    }
}
