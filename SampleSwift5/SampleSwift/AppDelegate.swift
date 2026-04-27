//
//  AppDelegate.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
import AbtoVoipSDK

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
    var providerDelegate: AbtoSimpleCallProvider?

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
        providerDelegate = AbtoSimpleCallProvider(delegate: self)
        providerDelegate?.abtoPhone.config().load(fromUserDefaults: SETTINGS_KEY)

//        NSLog("NSLOG App started :\(launchOptions)")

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
        providerDelegate?.abtoPhone.deinitialize()
    }
    
}

extension AppDelegate {
    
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
}

extension AppDelegate: AbtoSimpleCallProviderDelegate {
    

    func sipCallMatchId(_ inviteRequest: String?, andRemoteContact remoteContact: String?) -> String? {
        return AbtoSimpleCallProvider.parseSipPacket(inviteRequest, header: "Call-ID")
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
