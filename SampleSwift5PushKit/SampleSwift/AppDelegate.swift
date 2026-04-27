//
//  AppDelegate.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import CallKit
import Intents
import PushKit
import UserNotifications
import UIKit
import AbtoVoipSDK
import Contacts

class ImMessage {
    var from: String
    var to: String
    var text: String
    var isRead: Bool
    
    init(from: String, to: String, text: String, isRead: Bool) {
        self.from = from
        self.to = to
        self.text = text
        self.isRead = isRead
    }
}

@UIApplicationMain

class AppDelegate: UIResponder, UIApplicationDelegate {
    
    var window: UIWindow?
    var imMessages: [ImMessage]?
    var providerDelegate: AbtoCallKitPushKitProvider?

    open class var shared: AppDelegate {
        get {
            return UIApplication.shared.delegate as! AppDelegate
        }
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) {
            (granted, error) in
            //Parse errors and track state
            
            if (!granted) {
                DispatchQueue.main.async {
                    let notificationsDisabled = UIAlertController.createAlert(title: "Notifications settings", message: "Notifications are disabled, please consider enabling them")
                    self.window?.rootViewController?.present(notificationsDisabled, animated: true, completion: nil)
                }
            }
        }
        
        application.registerForRemoteNotifications()

        initAppearance()
        restoreIms()
        
        AbtoPhoneConfig.licenseUserId = "{Trial...}"
        AbtoPhoneConfig.licenseKey = "{V0exUTjAafwV...}"
        
        // basic license information verification
        if (AbtoPhoneConfig.licenseUserId?.isEmpty ?? true) || (AbtoPhoneConfig.licenseUserId == "{Trial...}") {
            DispatchQueue.main.async {
                let licenseAlert = UIAlertController.createAlert(title: "License information", message: "Use correct license UserId in AbtoPhoneConfig.licenseUserId assignment. For a trial or full license information contact sales@voipsipsdk.com or visit https://voipsipsdk.com/")
                self.window?.rootViewController?.present(licenseAlert, animated: true, completion: nil)
            }
        }
        
        if (AbtoPhoneConfig.licenseKey?.isEmpty ?? true) || (AbtoPhoneConfig.licenseKey == "{V0exUTjAafwV...}") {
            DispatchQueue.main.async {
                let licenseAlert = UIAlertController.createAlert(title: "License information", message: "Use correct license Key in AbtoPhoneConfig.licenseKey assignment. For a trial or full license information contact sales@voipsipsdk.com or visit https://voipsipsdk.com/")
                self.window?.rootViewController?.present(licenseAlert, animated: true, completion: nil)
            }
        }
        // basic license information verification

        // Enable ABTO SDK logging
        AbtoPhoneConfig.logLevel = 5

        // Use phoneNumber as HandleType
        providerDelegate = AbtoCallKitPushKitProvider(handleType: .phoneNumber, callCleanupInterval: 5, callRingInterval: 20, delegate: self)
        providerDelegate?.abtoPhone.config().load(fromUserDefaults: SETTINGS_KEY)
        
        if CNContactStore.authorizationStatus(for: .contacts) == .notDetermined {
            let store = CNContactStore()
            store.requestAccess(for: .contacts) { access, error in
                if let error = error {
                    let failInfo = UIAlertController.createAlert(title: "Contacts access failed", message: "No support for Siri calls using contact name: \(error)")
                    self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)
                }
            }
        }

#if targetEnvironment(simulator)
        // iOS simulator does not fully support CallKit framework and might work inconsistently
        // or fail in some scenarios whereas same cases works fine on real device,
        // e.g. premature explicit finish of incoming calls, etc
        
        DispatchQueue.main.async {
            let simulatorInfo = UIAlertController.createAlert(title: "iOS Simulator detected", message: "Note that iOS simulator does not work correctly with CallKit API's and part of functionality might fail or work incorrectly. Please, use real device to test functionality based on CallKit")
            self.window?.rootViewController?.present(simulatorInfo, animated: true, completion: nil)
        }

#endif
        
        return true
    }
    
    func initAppearance() {
        UINavigationBar.appearance().barTintColor = RGBA(45, 125, 0, 0.7)
        UINavigationBar.appearance().tintColor = RGBA(0, 50, 115, 0.8)
        
        UITabBar.appearance().barTintColor = RGBA(45, 80, 0, 0.7)
        UITabBar.appearance().tintColor = RGBA(0, 50, 115, 0.8)
        
        UILabel.appearance(whenContainedInInstancesOf: [UITextField.self]).textColor = UIColor.gray
    }
    
    func applicationWillResignActive(_ application: UIApplication) {
    }
    
    func applicationWillEnterForeground(_ application: UIApplication) {
        UIApplication.shared.applicationIconBadgeNumber = 0
    }
    
    func applicationWillTerminate(_ application: UIApplication) {
        //phone?.deinitialize()
        providerDelegate = nil
    }
    
    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        
        guard let intent = userActivity.interaction?.intent else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "Intent is unavailable")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

//        NSLog("NSLOG App intent \(userActivity)")

        guard self.isSipConfigured() else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "SIP not configured")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

        // IM message
        if let messageIntent = intent as? INSendMessageIntent {
            if #available(iOS 14.0, *) {
                guard messageIntent.outgoingMessageType == .outgoingMessageText else {
                    let failInfo = UIAlertController.createAlert(title: "Failed", message: "Support only text messages")
                    self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

                    return false
                }
            }
            guard let contact = messageIntent.recipients?.first else {
                let failInfo = UIAlertController.createAlert(title: "Failed", message: "Contact is unavailable")
                self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

                return false
            }
            
            return startChat(contact: contact, message: messageIntent.content)
        }

        // start Call
        if #available(iOS 13.0, *) {
            // new intents
            if let callIntent = intent as? INStartCallIntent {
                guard let contact = callIntent.contacts?.first else {
                    let failInfo = UIAlertController.createAlert(title: "Failed", message: "Contact is unavailable")
                    self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

                    return false
                }

                let isVideo = callIntent.callCapability == .videoCall

                return startCall(contact: contact, isVideo: isVideo)
            }
        }
        
        // fallback to old intents
        if let callIntent = intent as? INStartAudioCallIntent {
            guard let contact = callIntent.contacts?.first else {
                let failInfo = UIAlertController.createAlert(title: "Failed", message: "Contact is unavailable")
                self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

                return false
            }

            return startCall(contact: contact, isVideo: false)
        } else if let callIntent = intent as? INStartVideoCallIntent {
            guard let contact = callIntent.contacts?.first else {
                let failInfo = UIAlertController.createAlert(title: "Failed", message: "Contact is unavailable")
                self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

                return false
            }

            return startCall(contact: contact, isVideo: true)
        }

        return false
    }
}

extension AppDelegate {
        
    static func isNumber(value: String) -> Bool {
        let characters = CharacterSet.decimalDigits.inverted
        return !value.isEmpty && value.rangeOfCharacter(from: characters) == nil
    }

    func startCall(contact: INPerson, isVideo: Bool) -> Bool {
        let displayName = contact.displayName
        var handle = contact.personHandle?.value
        
        if handle == nil && AppDelegate.isNumber(value: displayName) {
            handle = displayName
        }
        
        guard let handle = handle else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "Number is unavailable")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

        // handle might include extra unicode characters,
        // which leads to broken startCall due to
        // incorrect characters in formed SIP URL
        // truncate them
        let number = handle.replacingOccurrences(of: "\\p{Cf}", with: "", options: .regularExpression)
        
        // register on server
        guard providerDelegate?.abtoPhone.finalizeConfiguration() ?? false else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "Unable to register skip calling")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

        let call = providerDelegate?.startCall(number, isVideo: isVideo, displayName: displayName)
        
        return call != nil
    }
    
    func startChat(contact: INPerson, message: String?) -> Bool {
        let displayName = contact.displayName
        var handle = contact.personHandle?.value
        
        if handle == nil && AppDelegate.isNumber(value: displayName) {
            handle = displayName
        }
        
        guard let handle = handle else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "Number is unavailable")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

        guard let message = message else {
            let failInfo = UIAlertController.createAlert(title: "Failed", message: "No message")
            self.window?.rootViewController?.present(failInfo, animated: true, completion: nil)

            return false
        }

        return providerDelegate?.abtoPhone.sendTextMessage(handle, withBody: message) ?? false
    }
    
    func imPrefKey() -> String {
        guard let config = providerDelegate?.abtoPhone.config(), let user = config.regUser, let domain = config.regDomain else {
            return IM_HISTORY_KEY
        }

        return "\(IM_HISTORY_KEY):\(domain):\(user)"
    }
    
    func addMessage(_ message: ImMessage) {
        imMessages! += [message]
    }
    
    func storeIms() {
        var history = [[String: Any]]()
        if let messages = imMessages {
            for i in 0..<messages.count {
                let message = messages[i]
                let entry = [
                    IM_TO_KEY: message.to,
                    IM_FROM_KEY: message.from,
                    IM_BODY_KEY: message.text,
                    IM_IS_READ_KEY: message.isRead ? "YES" : "NO"
                ]
                history.append(entry)
            }
        }
        
        let defaults = UserDefaults.standard
        defaults.set(history, forKey: imPrefKey())
        defaults.synchronize()
    }
    
    func restoreIms() {
        if imMessages?.isEmpty == false {
            imMessages?.removeAll()
        } else {
            imMessages = [ImMessage]()
        }
        let userDefaults = UserDefaults.standard
        let history = userDefaults.object(forKey: imPrefKey()) as? [[String: Any]]
        if let array = history {
            for i in 0..<array.count {
                let entry = array[i]
                let from = entry[IM_FROM_KEY] as? String ?? ""
                let to = entry[IM_TO_KEY] as? String ?? ""
                let text = entry[IM_BODY_KEY] as? String ?? ""
                let readFlag = entry[IM_IS_READ_KEY] as? String ?? ""
                let message = ImMessage(from: from, to: to, text: text, isRead: readFlag == "YES")
                
                imMessages! += [message]
            }
        }
    }
    
    func newImCount() -> Int {
        var count = 0
        for i in 0..<imMessages!.count {
            let msg = imMessages![i]
            if !msg.isRead {
                count += 1
            }
        }
        return count
    }

    func displayNotification(rid: String, title: String, body: String, badge: NSInteger, userInfo: [AnyHashable : Any]) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = UNNotificationSound.default
        content.badge = badge as NSNumber
        content.userInfo = userInfo
        let request = UNNotificationRequest(identifier: rid, content: content, trigger: nil) // Schedule the notification.
        let center = UNUserNotificationCenter.current()
        center.add(request) { (error : Error?) in
            if let theError = error {
                // Handle any errors
                print("\(rid) display error \(theError)")
            }
        }
    }

}

extension AppDelegate: AbtoCallKitPushKitProviderDelegate {
    
    func isValidVoipPush(_ pushPayload: [AnyHashable : Any]) -> Bool {
        guard let apnsValue = pushPayload["aps"] as? [AnyHashable : Any], (apnsValue["call-id"] as? String) != nil, (pushPayload["from-uri"] as? String) != nil else {
            return false
        }
        
        return true
    }
    
    func pushCallerName(_ pushPayload: [AnyHashable : Any]) -> String? {
        return pushPayload["display-name"] as? String
    }
    
    func pushCallerNumber(_ pushPayload: [AnyHashable : Any]) -> String? {
        guard let fromUriValue = pushPayload["from-uri"] as? String else {
            return nil
        }
        return AbtoPhoneInterface.sipUriUsername(fromUriValue)
    }
    
    func pushCallMatchId(_ pushPayload: [AnyHashable : Any]) -> String? {
        guard let apnsValue = pushPayload["aps"] as? [AnyHashable : Any] else {
            return nil
        }
        
        return apnsValue["call-id"] as? String
    }
    
    func pushCallerContactId(_ pushPayload: [AnyHashable : Any]) -> String? {
        return nil
    }
    
    func pushIsVideoCall(_ pushPayload: [AnyHashable : Any]) -> Bool {
        return false
    }

    func sipCallMatchId(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String? {
        return AbtoCallKitProvider.parseSipPacket(inviteRequest, header: "Call-ID")
    }
    
    func sipCallerName(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String? {
        return AbtoPhoneInterface.sipUriDisplayName(remoteContact)
    }
    
    func sipCallerNumber(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String? {
        return AbtoPhoneInterface.sipUriUsername(remoteContact)
    }
    
    func sipCallerContactId(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String? {
        return nil
    }
    
    func anonymousNumber() -> String {
        return "***"
    }
    
    func isSipConfigured() -> Bool {
        return UserDefaults.standard.bool(forKey: AUTOLOGIN_KEY)
    }
}
