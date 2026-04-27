//
//  AbtoCallKitPushKitProvider+PushKit.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
import CallKit
import PushKit
import AbtoVoipSDK

protocol AbtoCallKitPushKitProviderDelegate : AbtoCallKitProviderDelegate {
    
    // MARK: Delegate to cover VoIP payload, Push & SIP transaction matching, etc

    // extract information from VoIP Push
    func isValidVoipPush(_ pushPayload: [AnyHashable : Any]) -> Bool
    func pushCallerName(_ pushPayload: [AnyHashable : Any]) -> String?
    func pushCallerNumber(_ pushPayload: [AnyHashable : Any]) -> String?
    func pushCallMatchId(_ pushPayload: [AnyHashable : Any]) -> String?
    func pushCallerContactId(_ pushPayload: [AnyHashable : Any]) -> String?
    func pushIsVideoCall(_ pushPayload: [AnyHashable : Any]) -> Bool
}

class AbtoCallKitPushKitProvider: AbtoCallKitProvider {
    
    // MARK: PushKit
    let cleanupInterval: TimeInterval
    let ringInterval: TimeInterval
    var voipToken: String?

    lazy var voipRegistry: PKPushRegistry = {
        let voipRegistry = PKPushRegistry(queue: nil)
        voipRegistry.delegate = self
        voipRegistry.desiredPushTypes = [.voIP]
        return voipRegistry
    }()

    lazy var incomingCallTimeout: Timer = {
        let incomingCallTimeout = Timer.scheduledTimer(withTimeInterval: 1, repeats: true, block: { [self] (timer) in
            self.checkCallTimeouts(cleanupInterval: self.cleanupInterval, ringInterval: self.ringInterval)
        })
        return incomingCallTimeout
    }()

    init(handleType cxHandleType: CXHandle.HandleType, callCleanupInterval cleanupInterval: Double, callRingInterval ringInterval: Double, delegate callKitDelegate: AbtoCallKitProviderDelegate) {
        self.cleanupInterval = cleanupInterval
        self.ringInterval = ringInterval
        super.init(handleType: cxHandleType, delegate: callKitDelegate)
        voipToken = AbtoCallKitPushKitProvider.formatToken(voipRegistry.pushToken(for: .voIP))
        incomingCallTimeout.tolerance = 0.1
    }

    deinit {
        incomingCallTimeout.invalidate()
    }
    
}

extension AbtoCallKitPushKitProvider : PKPushRegistryDelegate {

    // MARK: PushKit delegate

    public func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
        guard .voIP == type, let currentToken = AbtoCallKitPushKitProvider.formatToken(pushCredentials.token), currentToken.count != 0 else {
            // skip due to not our token type or bad token
            return
        }

        abtoPhone.logMsg("PUSH token \(currentToken)", withLevel: 5, forSender: "PushKitWrapper")
        self.voipToken = currentToken
    }
    
    public func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        guard .voIP == type else {
            // skip not our token type
            return
        }
        
        // Notify about PUSH token invalidate
        abtoPhone.logMsg("PUSH token invalidated", withLevel: 5, forSender: "PushKitWrapper")
        self.voipToken = nil
    }
    
    public func pushRegistry(_ registry: PKPushRegistry, didReceiveIncomingPushWith payload: PKPushPayload, for type: PKPushType, completion: @escaping () -> Void) {
        guard .voIP == type else {
            // skip not our token type
            abtoPhone.logMsg("Received push of non VoIP type \(type)", withLevel: 5, forSender: "PushKitWrapper")
            return
        }
        
        abtoPhone.logMsg("Received VoIP push with payload \(payload.dictionaryPayload)", withLevel: 5, forSender: "PushKitWrapper")

        let pushDelegate = delegate as? AbtoCallKitPushKitProviderDelegate
        let apsPayload = payload.dictionaryPayload
        var isExpectedPush: Bool
        let hasVideo: Bool
        var number: String?
        var callID: String?
        var displayName: String?
        var contactId: String?

        if let pushDelegate = pushDelegate {
            isExpectedPush = pushDelegate.isSipConfigured() && pushDelegate.isValidVoipPush(apsPayload)

            if isExpectedPush {
                hasVideo = pushDelegate.pushIsVideoCall(apsPayload)
                number = pushDelegate.pushCallerNumber(apsPayload)
                displayName = pushDelegate.pushCallerName(apsPayload)
                contactId = pushDelegate.pushCallerContactId(apsPayload)
                callID = pushDelegate.pushCallMatchId(apsPayload)
            } else {
                hasVideo =  false
            }
        } else {
            isExpectedPush = false
            hasVideo = false
        }

        if !isExpectedPush || AbtoCallKitProvider.isInvalidIdValue(number) || AbtoCallKitProvider.isInvalidIdValue(callID) {
            isExpectedPush = false
            callID = NSUUID().uuidString
            number = delegate.anonymousNumber()
            displayName = number
        }
        
        let phoneNumber = number ?? delegate.anonymousNumber()
        
        let remoteContact = "sip:\(phoneNumber)@dummyhost"
        abtoPhone.logMsg("Is expected VoIP push \(isExpectedPush ? "yes" : "no")", withLevel: 5, forSender: "PushKitWrapper")
        
        reportIncomingCall(kPushkitId, withNumber: phoneNumber, andDisplayName: displayName, andCallId: callID, andContactId: contactId, withCompletion: { [self] error, call in

            if isExpectedPush {
                // VoIP push in expected format
                if (error == nil) && (call.internalId != kInvalidCallId) {
                    abtoPhone.logMsg("Inject incomingCall event \(call.internalId)", withLevel: 5, forSender: "PushKitWrapper")

                    let event = AbtoPhoneEvent.callIncoming(call.internalId, remoteContact)
                    NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
                }
            } else {
                abtoPhone.logMsg("Finish call due to unexpected VoIP Push", withLevel: 5, forSender: "PushKitWrapper")
                DispatchQueue.main.async(execute: { [self] in
                    // Mark as failed
                    call.hangupAction = nil
                    call.isErrorCall = true
                    finishedCall(call)
                })
            }

            completion()
        }, callFinishBlock: { [self] call, code, message in
            abtoPhone.logMsg("Inject callDisconnected event \(call.internalId)", withLevel: 5, forSender: "PushKitWrapper")

            let event = AbtoPhoneEvent.callDisconnected(call.internalId, code, message)
            NotificationCenter.default.post(name: .AbtoPhoneEvent, object: event)
        }, hasVideo: hasVideo)
        
        if (isExpectedPush) {
            abtoPhone.finalizeConfiguration()
        }
    }
    
    public func pushRegistry(_ registry: PKPushRegistry, didReceiveIncomingPushWith payload: PKPushPayload, for type: PKPushType) {
        if #available(iOS 11.0, *) {
            return
        }
        pushRegistry(registry, didReceiveIncomingPushWith: payload, for: type, completion: {
            // dummy
        })
    }
}

extension AbtoCallKitPushKitProvider {
    
    static func formatToken(_ deviceToken: Data?) -> String? {
        guard let deviceToken = deviceToken else {
            return nil
        }
        
        return deviceToken.map { String(format: "%02hhx", $0) }.joined()
    }
}
