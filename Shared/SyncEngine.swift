import CloudKit
import Foundation
import MultipeerConnectivity

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// 同步引擎：同一局域网走 Multipeer 直连，iCloud 可用时再写入 CloudKit。
@MainActor
final class SyncEngine: NSObject, ObservableObject {
    @Published private(set) var statusText = "仅本机"
    @Published private(set) var nearbyConnected = false
    @Published private(set) var cloudAvailable = false

    var onSnapshot: ((SessionSnapshot) -> Void)?
    var onCommand: ((SessionCommand, DeviceRole) -> Void)?
    var onHistory: ((ActivityLogPayload) -> Void)?
    var onPeerConnected: (() -> Void)?

    private let role: DeviceRole
    private let serviceType = "sitbreak-sync"
    private let peerID: MCPeerID
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    /// Multipeer 邀请回调必须同步接受，不能切到主线程后再回复。
    nonisolated(unsafe) private var inviteSession: MCSession?
    nonisolated(unsafe) private var localPeerName = ""

    private let container = CKContainer(identifier: "iCloud.cn.kylebing.SitBreak")
    private let recordID = CKRecord.ID(recordName: "current-session")
    private let historyRecordID = CKRecord.ID(recordName: "activity-log")
    private var cloudTimer: Timer?
    private var lastCloudUpdatedAt: Date?
    private var lastCloudMacSeenAt: Date?
    private var lastCloudHistoryUpdatedAt: Date?

    init(role: DeviceRole) {
        self.role = role
        #if os(iOS)
        let name = UIDevice.current.name
        #else
        let name = Host.current().localizedName ?? "Mac"
        #endif
        let peer = MCPeerID(displayName: String(name.prefix(60)))
        self.peerID = peer
        super.init()
        self.localPeerName = peer.displayName
    }

    func start() {
        startNearby()
        startCloud()
    }

    func publish(_ snapshot: SessionSnapshot) {
        let envelope = SyncEnvelope(kind: .snapshot, snapshot: snapshot, command: nil, history: nil, sentAt: Date(), sentBy: role)
        sendNearby(envelope)
        Task { await saveCloud(snapshot) }
    }

    func send(command: SessionCommand) {
        let envelope = SyncEnvelope(kind: .command, snapshot: nil, command: command, history: nil, sentAt: Date(), sentBy: role)
        sendNearby(envelope)
    }

    func publish(history: ActivityLogPayload) {
        let envelope = SyncEnvelope(kind: .history, snapshot: nil, command: nil, history: history, sentAt: Date(), sentBy: role)
        sendNearby(envelope)
        Task { await saveCloudHistory(history) }
    }

    private func startNearby() {
        let session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        self.session = session
        self.inviteSession = session

        let advertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: ["role": role.rawValue], serviceType: serviceType)
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
        self.advertiser = advertiser

        let browser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
        browser.delegate = self
        browser.startBrowsingForPeers()
        self.browser = browser
        refreshStatus()
    }

    private func sendNearby(_ envelope: SyncEnvelope) {
        guard let session, !session.connectedPeers.isEmpty else { return }
        guard let data = try? JSONEncoder().encode(envelope) else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: .reliable)
    }

    private func handle(_ data: Data) {
        guard let envelope = try? JSONDecoder().decode(SyncEnvelope.self, from: data) else { return }
        switch envelope.kind {
        case .snapshot:
            if let snapshot = envelope.snapshot {
                onSnapshot?(snapshot)
            }
        case .command:
            if let command = envelope.command {
                onCommand?(command, envelope.sentBy)
            }
        case .history:
            if let history = envelope.history {
                onHistory?(history)
            }
        }
    }

    private func startCloud() {
        cloudTimer?.invalidate()
        cloudTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.pullCloud()
            }
        }
        Task { await pullCloud() }
    }

    private func pullCloud() async {
        do {
            let status = try await container.accountStatus()
            cloudAvailable = status == .available
            guard cloudAvailable else {
                refreshStatus()
                return
            }
            let record = try await container.privateCloudDatabase.record(for: recordID)
            guard let payload = record["payload"] as? String,
                  let data = payload.data(using: .utf8),
                  let snapshot = try? JSONDecoder().decode(SessionSnapshot.self, from: data) else {
                refreshStatus()
                return
            }
            let macSeen = snapshot.lastMacSeenAt ?? .distantPast
            let knownMacSeen = lastCloudMacSeenAt ?? .distantPast
            if lastCloudUpdatedAt == nil
                || snapshot.updatedAt > lastCloudUpdatedAt!
                || macSeen > knownMacSeen {
                lastCloudUpdatedAt = snapshot.updatedAt
                lastCloudMacSeenAt = snapshot.lastMacSeenAt
                onSnapshot?(snapshot)
            }
            await pullCloudHistory()
            refreshStatus()
        } catch let error as CKError where error.code == .unknownItem {
            cloudAvailable = true
            await pullCloudHistory()
            refreshStatus()
        } catch {
            cloudAvailable = false
            refreshStatus()
        }
    }

    private func pullCloudHistory() async {
        do {
            let record = try await container.privateCloudDatabase.record(for: historyRecordID)
            guard let payload = record["payload"] as? String,
                  let data = payload.data(using: .utf8),
                  let history = try? JSONDecoder().decode(ActivityLogPayload.self, from: data) else {
                return
            }
            if lastCloudHistoryUpdatedAt == nil || history.updatedAt > lastCloudHistoryUpdatedAt! {
                lastCloudHistoryUpdatedAt = history.updatedAt
                onHistory?(history)
            }
        } catch let error as CKError where error.code == .unknownItem {
            return
        } catch {
            return
        }
    }

    private func saveCloud(_ snapshot: SessionSnapshot) async {
        do {
            let status = try await container.accountStatus()
            guard status == .available else { return }
            let database = container.privateCloudDatabase
            let record: CKRecord
            do {
                record = try await database.record(for: recordID)
                if let payload = record["payload"] as? String,
                   let data = payload.data(using: .utf8),
                   let remote = try? JSONDecoder().decode(SessionSnapshot.self, from: data),
                   remote.updatedAt > snapshot.updatedAt {
                    return
                }
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: "Session", recordID: recordID)
            }
            let data = try JSONEncoder().encode(snapshot)
            record["payload"] = String(data: data, encoding: .utf8) as CKRecordValue?
            record["updatedAt"] = snapshot.updatedAt as CKRecordValue
            _ = try await database.save(record)
            lastCloudUpdatedAt = snapshot.updatedAt
            cloudAvailable = true
            refreshStatus()
        } catch {
            cloudAvailable = false
            refreshStatus()
        }
    }

    private func saveCloudHistory(_ history: ActivityLogPayload) async {
        do {
            let status = try await container.accountStatus()
            guard status == .available else { return }
            let database = container.privateCloudDatabase
            let record: CKRecord
            var merged = history
            do {
                record = try await database.record(for: historyRecordID)
                if let payload = record["payload"] as? String,
                   let data = payload.data(using: .utf8),
                   let remote = try? JSONDecoder().decode(ActivityLogPayload.self, from: data) {
                    merged.spans = ActivityStore.coalesce(remote.spans + history.spans)
                    merged.updatedAt = Date()
                }
            } catch let error as CKError where error.code == .unknownItem {
                record = CKRecord(recordType: "ActivityLog", recordID: historyRecordID)
            }
            let data = try JSONEncoder().encode(merged)
            record["payload"] = String(data: data, encoding: .utf8) as CKRecordValue?
            record["updatedAt"] = merged.updatedAt as CKRecordValue
            _ = try await database.save(record)
            lastCloudHistoryUpdatedAt = merged.updatedAt
            if merged.spans != history.spans {
                onHistory?(merged)
            }
            cloudAvailable = true
            refreshStatus()
        } catch {
            cloudAvailable = false
            refreshStatus()
        }
    }

    private func refreshStatus() {
        nearbyConnected = !(session?.connectedPeers.isEmpty ?? true)
        if nearbyConnected && cloudAvailable {
            statusText = "附近和 iCloud 已同步"
        } else if nearbyConnected {
            statusText = "附近设备已连接"
        } else if cloudAvailable {
            statusText = "iCloud 已同步"
        } else {
            statusText = "仅本机"
        }
    }
}

extension SyncEngine: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor in
            self.refreshStatus()
            if state == .connected {
                self.onPeerConnected?()
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        Task { @MainActor in
            self.handle(data)
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension SyncEngine: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(true, inviteSession)
    }
}

extension SyncEngine: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        guard let session = inviteSession else { return }
        // 只让一侧发起邀请，避免双方同时邀请导致互相拒绝。
        if peerID.displayName > localPeerName {
            browser.invitePeer(peerID, to: session, withContext: nil, timeout: 12)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
}
