//
//  AbtoCallKitPushKitProvider.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
import UserNotifications
import AbtoVoipSDK

let kInitialCallIndex = 100
let kMaxCallIndex  = 100 + 1000

protocol AbtoSimpleCallProviderDelegate {

    // MARK: Delegate to cover SIP parsing for CallKit
    
    // extract information from SIP INVITE message
    func sipCallMatchId(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String?
    func sipCallerName(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String?
    func sipCallerNumber(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String?
    func sipCallerContactId(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String?
    
    // Common information
    func anonymousNumber() -> String
}

public class AbtoSimpleCallProvider: NSObject {
    
    // MARK: Main class properties and methods

    let delegate: AbtoSimpleCallProviderDelegate

    private(set) lazy var abtoPhone: AbtoPhoneInterface = {
        return AbtoPhoneInterface()
    }()

    private(set) var frontCamera = true

    var mwiStatus: [AnyHashable]?
    var registered = false
    var networkAvailable = false
    var audioSessionActive = false

    var currentCalls: [UUID : AbtoCall] = [:]

    init(delegate callKitDelegate: AbtoSimpleCallProviderDelegate) {
        delegate = callKitDelegate

        super.init()

        // Initiailze ABTO SIP SDK
        abtoPhone.initialize(self, withBackground: true)
    }
    
    func startCall(_ handle: String, isVideo video: Bool, displayName: String?) -> AbtoCall? {
        let currentCall = AbtoCall(phone: abtoPhone, callId: synthesizeCallId(), handle: handle, outgoing: true, video: video)
        currentCall.displayName = displayName ?? ""
        
        abtoPhone.logMsg("startCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "GenericCallWrapper")

        currentCalls[currentCall.uuid] = currentCall

        guard currentCall.startCall() else {
            abtoPhone.logMsg("CallKit: Finish ougoing call rejected by SDK with call \(currentCall.uuid)", withLevel: 5, forSender: "PushKitWrapper")
            abtoPhone.logMsg("startCall rejected by SDK", withLevel: 5, forSender: "PushKitWrapper")

            currentCall.isErrorCall = true
            
            finishedCall(currentCall)

            return nil
        }

        let remoteContact = "sip:\(handle)@dummyhost"
        
        let event = AbtoPhoneEvent.callOutgoing(currentCall.sipId, remoteContact)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
        
        return currentCall
    }

    func answerCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall, !currentCall.isOutgoing else {
            return
        }

        abtoPhone.logMsg("answerCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")

        currentCall.callInjectDate = nil

        if !currentCall.answerCall(200) {
            abtoPhone.logMsg("answerCall fail with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        }
    }
    
    func endCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall else {
            return
        }

        abtoPhone.logMsg("endCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")

        if !currentCall.endCall(486) {
            abtoPhone.logMsg("endCall fail with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        }
    }

    func holdResumeCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall else {
            return
        }

        abtoPhone.logMsg("holdResumeCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")

        if !currentCall.holdToggleCall() {
            abtoPhone.logMsg("holdResumeCall fail with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        }
    }
    
    func muteMicrophoneInCall(_ currentCall: AbtoCall?, state: Bool) {
        guard let currentCall = currentCall else {
            return
        }
        
        abtoPhone.logMsg("muteMicrophoneInCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")

        currentCall.muteCall(state)
    }
    
    func sendDtmfInCall(_ currentCall: AbtoCall?, dtmf: String) {
        guard let currentCall = currentCall else {
            return
        }
        
        abtoPhone.logMsg("sendDtmfInCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")

        currentCall.sendDtmf(dtmf)
    }
    
    func transferCall(_ currentCall: AbtoCall?, toContact: String) {
        guard let currentCall = currentCall else {
            return
        }
        
        abtoPhone.logMsg("transferCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        
        currentCall.transferCall(toContact)
    }
    
    func startRecordingCall(_ currentCall: AbtoCall?, filename: String) -> Bool {
        guard let currentCall = currentCall else {
            return false
        }
        
        abtoPhone.logMsg("startRecordCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        
        return currentCall.startRecordingCall(filename)
    }
    
    func stopRecordingCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall else {
            return
        }
        
        abtoPhone.logMsg("stopRecordCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        
        currentCall.stopRecordingCall()
    }

    func switchCamera(_ currentCall: AbtoCall?, toFront: Bool) {
        guard let currentCall = currentCall else {
            return
        }
        
        if currentCall.switchCamera(toFront: toFront) {
            frontCamera = toFront
        }
    }

    class func parseSipPacket(_ packet: String?, header searchHeader: String?) -> String? {
        guard let packet = packet as NSString?, packet.length > 0 else {
            return nil
        }
        
        var searchRange = NSRange(location: 0, length: packet.length)

        repeat {
            let lineSplitRange = packet.range(of: "\r\n", options: [], range: searchRange)

            guard lineSplitRange.location != NSNotFound, searchRange.location != lineSplitRange.location else {
                return nil
            }
            
            let headerRange = NSRange(location: searchRange.location, length: lineSplitRange.location - searchRange.location)

            searchRange.location = lineSplitRange.location + lineSplitRange.length
            searchRange.length = packet.length - searchRange.location
            
            let delimiterRange = packet.range(of: ":", options: [], range: headerRange)

            if delimiterRange.location != NSNotFound {
                let nameRange = NSRange(location: headerRange.location, length: delimiterRange.location - headerRange.location)
                let headerName = packet.substring(with: nameRange)

                if searchHeader == headerName {
                    let valueRange = NSRange(location: delimiterRange.location + delimiterRange.length, length: lineSplitRange.location - delimiterRange.location - delimiterRange.length)
                    let headerValue = packet.substring(with: valueRange)

                    //                return headerValue;
                    return headerValue.trimmingCharacters(in: CharacterSet.whitespaces)
                }
            }

        } while true
    }
}

extension AbtoSimpleCallProvider : AbtoPhoneInterfaceObserver {

    // MARK: ABTO VoIP SDK delegate

    public func onRegistered(_ accId: Int) {
        self.registered = true

        let event = AbtoPhoneEvent.registerSuccess(accId)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onRegistrationFailed(_ accId: Int, statusCode: Int32, statusText: String) {
        self.registered = false

        let event = AbtoPhoneEvent.registerFailed(accId, Int(statusCode), statusText)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onUnRegistered(_ accId: Int) {
        self.registered = false

        let event = AbtoPhoneEvent.unregister(accId)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onRemoteAlerting(_ accId: Int, statusCode: Int32) {
        let event = AbtoPhoneEvent.remoteAlerting(accId, Int(statusCode))
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onIncomingCall(_ callId: Int, remoteContact: String) {
        // Dummy, SDK will trigger onIncomingCall:remoteContact:andInviteRequest:
    }

    public func onIncomingCall(_ callId: Int, remoteContact: String, andInviteRequest inviteRequest: String) {
        let number = self.delegate.sipCallerNumber(inviteRequest, andRemoteContact: remoteContact) ?? self.delegate.anonymousNumber()
        let displayName = self.delegate.sipCallerName(inviteRequest, andRemoteContact: remoteContact)
        let contactId = self.delegate.sipCallerContactId(inviteRequest, andRemoteContact: remoteContact)
        var callUUID = self.delegate.sipCallMatchId(inviteRequest, andRemoteContact: remoteContact)
        let hasVideo = callId != kInvalidCallId ? abtoPhone.isVideoCall(callId) : false

        if callUUID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" == "" {
            callUUID = UUID().uuidString
            abtoPhone.logMsg("Invite does not include custom header value for call matching using random value '\(callUUID ?? "")'", withLevel: 5, forSender: "PushKitWrapper")
        }
        
        reportIncomingCall(callId, withNumber: number, andDisplayName: displayName, andCallId: callUUID, andContactId: contactId, withCompletion: { error, call in

            if callId != kInvalidCallId {
                // Emit signal only for real calls
                let event = AbtoPhoneEvent.callIncoming(call.internalId, remoteContact)
                NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
            }

        }, callFinishBlock: { call, code, message in
            // TODO: check what is required here
        }, hasVideo: hasVideo)
        
    }
    
    public func onCallConnected(_ callId: Int, remoteContact: String) {
        let wrapperId = wrapperInternalCallId(callId)
        connectCall(bySipId: callId)
        
        let event = AbtoPhoneEvent.callConnected(wrapperId, remoteContact)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onCallDisconnected(_ callId: Int, remoteContact: String, statusCode: Int, message: String) {
        let wrapperId = wrapperInternalCallId(callId)
        _ = finishedCall(bySipId: callId)
        
        let event = AbtoPhoneEvent.callDisconnected(wrapperId, statusCode, message)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onCallAlerting(_ callId: Int, statusCode: Int32) {
        let wrapperId = wrapperInternalCallId(callId)
        alertedCall(bySipId: callId, alert: Int(statusCode))

        let event = AbtoPhoneEvent.callAlerting(wrapperId, Int(statusCode))
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onCallHeld(_ callId: Int, state: Bool) {
        let wrapperId = wrapperInternalCallId(callId)
        _ = callRemoteHold(bySipId: callId, status: state)
        
        let event = AbtoPhoneEvent.callHold(wrapperId, state)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onToneReceived(_ callId: Int, tone: Int) {
        let wrapperId = wrapperInternalCallId(callId)
        let event = AbtoPhoneEvent.callDtmfTone(wrapperId, tone)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onTextMessageReceived(_ from: String, to: String, body: String) {
        let event = AbtoPhoneEvent.textMessageReceived(from, to, body)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onTextMessageStatus(_ address: String, reason: String, status: Bool) {
        let event = AbtoPhoneEvent.textMessageStatus(address, reason, status)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onPresenceChanged(_ uri: String, status: PhoneBuddyStatus, note: String) {
        // Dummy, unused
    }
    
    public func onTransferStatus(_ callId: Int, statusCode: Int32, message: String) {
        let wrapperId = wrapperInternalCallId(callId)

        if statusCode == 200 {
            endCall(bySipId: callId)
        }

        let event = AbtoPhoneEvent.callTransfering(wrapperId, Int(statusCode), message)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onNetworkStateChanged(_ event: PhoneNetworkEvent, isIpv6 ipv6: Bool) {
        let event = AbtoPhoneEvent.networkStateChanged(event != .notReachable, ipv6)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onMwiInfo(_ accId: Int, withMimeType type: String, andText text: String) {
        let event = AbtoPhoneEvent.mwiInfo(accId, type, text)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onZrtpSas(_ callId: Int, sas: String, isVerified verified: Bool) {
        let event = AbtoPhoneEvent.callZrtpSas(callId, sas, verified)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onZrtpSecureState(_ callId: Int, secured: Bool) {
        let event = AbtoPhoneEvent.callZrtpSecureState(callId, secured)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
    public func onZrtpError(_ callId: Int, error: Int, subcode: Int) {
        let event = AbtoPhoneEvent.callZrtpError(callId, error, subcode)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
    }
    
}

extension AbtoSimpleCallProvider {
    
    // MARK: AbtoCall actions
    
    func reportIncomingCall(_ callId: Int, withNumber handle: String, andDisplayName displayName: String?, andCallId callID: String?, andContactId contactId: String?, withCompletion completion: @escaping (_ error: Error?, _ call: AbtoCall) -> Void, callFinishBlock finishBlock: @escaping (_ call: AbtoCall, _ code: Int, _ message: String) -> Void, hasVideo: Bool) {
        
        let currentCall = AbtoCall(phone: abtoPhone, callId: synthesizeCallId(), handle: handle, video: hasVideo)
        currentCall.callID = callID
        currentCall.finishBlock = finishBlock
        currentCall.sipId = callId

        if !AbtoSimpleCallProvider.isInvalidIdValue(displayName), let displayName = displayName {
            currentCall.displayName = displayName
        }

        currentCalls[currentCall.uuid] = currentCall
        
        completion(nil, currentCall)

        abtoPhone.logMsg("reportIncomingCall: new call created with callId \(callId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        if callId == kInvalidCallId {
            finishedCall(currentCall)
        } else {
            if currentCall.callInjectDate == nil {
                currentCall.callInjectDate = Date()
            }
            
            let badge = UIApplication.shared.applicationIconBadgeNumber + 1
            
            displayNotification(rid: "call\(callId)", title: "", body: "Incoming call from \(displayName ?? handle)", badge: badge, userInfo: nil)
        }
    }
    
    func connectCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall else {
            return
        }
        clearNotification(rid: "call\(currentCall.sipId)")
        
        currentCall.isConnected = true
        
        if currentCall.isOutgoing {
            abtoPhone.logMsg("connectCall outgoing  with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        } else {
            abtoPhone.logMsg("connectCall answered with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        }
        
        if currentCall.isVideo && !currentCall.isSendingVideo {
            currentCall.toggleVideoSend()
        }
    }
    
    func finishedCall(_ currentCall: AbtoCall?) {
        guard let currentCall = currentCall else {
            return
        }
        abtoPhone.logMsg("finishedCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        clearNotification(rid: "call\(currentCall.sipId)")

        if !currentCall.isEnded {
            currentCall.isEnded = true
        }
        
        currentCalls.removeValue(forKey: currentCall.uuid)
    }
    
    func alertedCall(_ currentCall: AbtoCall?, alert status: Int) {
        guard let currentCall = currentCall else {
            return
        }

        abtoPhone.logMsg("alertedCall with callId \(currentCall.sipId) and call '\(currentCall.uuid)'", withLevel: 5, forSender: "PushKitWrapper")
        
        currentCall.alertingStatus = status
    }
    
    func injectSdkEventsForBrokenCall(_ call: AbtoCall) {
        let remoteContact = "sip:\(call.callHandle)@dummyhost"
        
        let eventStart = AbtoPhoneEvent.callOutgoing(call.internalId, remoteContact)
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: eventStart)

        let eventEnd = AbtoPhoneEvent.callDisconnected(call.internalId, 500, "Internal Server Error")
        NotificationCenter.default.post(name: .AbtoPhoneEvent, object: eventEnd)
    }
    
    ///////////////////
    
    func connectCall(bySipId callId: Int) {
        abtoPhone.logMsg("connectCallById \(callId)", withLevel: 5, forSender: "PushKitWrapper")

        guard let currentCall = findCall(bySipId: callId) else {
            return
        }
        connectCall(currentCall)
    }
    
    func finishedCall(bySipId callId: Int) -> Bool {
        abtoPhone.logMsg("finishedCallById \(callId)", withLevel: 5, forSender: "PushKitWrapper")

        guard let currentCall = findCall(bySipId: callId) else {
            return false
        }
        finishedCall(currentCall)

        return true
    }
    
    func endCall(bySipId callId: Int) {
        abtoPhone.logMsg("endCallById \(callId)", withLevel: 5, forSender: "PushKitWrapper")

        guard let currentCall = findCall(bySipId: callId) else {
            return
        }
        endCall(currentCall)
    }
    
    func alertedCall(bySipId callId: Int, alert status: Int) {
        abtoPhone.logMsg("alertedCallById \(callId) status \(status)", withLevel: 5, forSender: "PushKitWrapper")

        guard let currentCall = findCall(bySipId: callId) else {
            return
        }
        
        alertedCall(currentCall, alert: status)
    }

    func callRemoteHold(bySipId callId: Int, status: Bool) -> Bool {
        abtoPhone.logMsg("callRemoteHoldById \(callId) status \(status)", withLevel: 5, forSender: "PushKitWrapper")

        guard let currentCall = findCall(bySipId: callId) else {
            return false
        }

        currentCall.isRemoteHold = status
        return true
    }
}

extension AbtoSimpleCallProvider {
    
    // MARK: Utilities
    
    func displayNotification(rid: String, title: String, body: String, badge: NSInteger, userInfo: [AnyHashable : Any]?) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = UNNotificationSound.default
        content.badge = badge as NSNumber
        if let userInfo = userInfo {
            content.userInfo = userInfo
        }
        let request = UNNotificationRequest(identifier: rid, content: content, trigger: nil) // Schedule the notification.
        let center = UNUserNotificationCenter.current()
        center.add(request) { (error : Error?) in
            if let theError = error {
                // Handle any errors
                print("\(rid) display error \(theError)")
            }
        }
    }
    
    func clearNotification(rid: String) {
        let list = [rid]
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: list)
        center.removeDeliveredNotifications(withIdentifiers: list)
    }

    func findCall(bySipId callId: Int) -> AbtoCall? {
        for currentCall in currentCalls.values {
            if currentCall.sipId == callId {
                return currentCall
            }
        }

        return nil
    }

    func findCall(byMatchId callId: String) -> AbtoCall? {
        for currentCall in currentCalls.values {
            if currentCall.callID == callId {
                return currentCall
            }
        }

        return nil
    }

    func wrapperInternalCallId(_ callId: Int) -> Int {
        let currentCall = findCall(bySipId: callId)

        return currentCall?.internalId ?? callId
    }
    
    func synthesizeCallId() -> Int {
        var callId = kInitialCallIndex
        synthesizeLoop: while callId < kMaxCallIndex {
            for currentCall in currentCalls.values {
                if callId == currentCall.internalId {
                    callId += 1
                    continue synthesizeLoop
                }
            }

            return callId
        }

        return kInvalidCallId
    }

    static func isInvalidIdValue(_ value: String?) -> Bool {
        guard let value = value, value.count > 0, value.trimmingCharacters(in: CharacterSet.whitespaces).count > 0 else {
            return true
        }

        return false
    }
}
