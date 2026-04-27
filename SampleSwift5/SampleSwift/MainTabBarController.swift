//
//  MainTabBarController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

extension Notification.Name {
    static let ImRemoveEvent = Notification.Name("ImRemoveEvent")
}

class MainTabBarController: UITabBarController {

    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.delegate = self
        
        let center = NotificationCenter.default
        
        center.addObserver(self, selector:#selector(onConnectionStatusNotification(_:)), name: .AbtoPhoneEvent, object: nil)
        center.addObserver(self, selector:#selector(onCallStatusNotification(_:)), name: .AbtoPhoneEvent, object: nil)
        center.addObserver(self, selector:#selector(onImStatusNotification(_:)), name: .AbtoPhoneEvent, object: nil)
        center.addObserver(self, selector:#selector(onRemoveImNotification(_:)), name: .ImRemoveEvent, object: nil)

        AppDelegate.shared.restoreIms()

        // Initial unread IM badge
        reloadImBadge()

        guard openActiveCall() else {
            return
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

extension MainTabBarController {

    @objc func onConnectionStatusNotification(_ notification: Notification) {
        guard let event = notification.object as? AbtoPhoneEvent, event.isRegisterEvent() else {
            return
        }

        switch event {
        case .unregister(_):
            UserDefaults.standard.removeObject(forKey: AUTOLOGIN_KEY)

            let transition: CATransition = CATransition()
            transition.duration = 0.5
            transition.timingFunction = CAMediaTimingFunction(name: .easeOut)
            transition.type = .fade
            navigationController?.view.layer.add(transition, forKey: "kCATransition")
            
            self.navigationController?.popViewController(animated: false)

        default:
            break
        }
    }
    
    @objc func onCallStatusNotification(_ notification: Notification) {
        guard let event = notification.object as? AbtoPhoneEvent, event.isCallEvent() else {
            return
        }

        switch event {
        case .callIncoming(_, _):
            performSegue(withIdentifier: "openCallView", sender: event)

        case .callOutgoing(_, _):
            performSegue(withIdentifier: "openCallView", sender: event)

        case .callDisconnected(_, _, _):
            if let callController = self.presentedViewController as? CallViewController {
                callController.dismiss(animated: UIApplication.shared.applicationState == .active, completion: nil)
            }

        default:
            break
        }
    }
    
    @objc func onImStatusNotification(_ notification: Notification) {
        guard let event = notification.object as? AbtoPhoneEvent, event.isImEvent() else {
            return
        }

        switch event {
        case let .textMessageReceived(from, to, text):
            let message = ImMessage(from: from, to: to, text: text, isRead: false)
            let appDelegate = AppDelegate.shared
            appDelegate.addMessage(message)
            appDelegate.storeIms()
            
            reloadImBadge()

        default:
            break
        }
    }
    
    @objc func onRemoveImNotification(_ notification: Notification) {
        reloadImBadge()
    }
}

extension MainTabBarController {

    //MARK: Custom methods
    
    func openActiveCall() -> Bool {
        guard let call = AppDelegate.shared.providerDelegate?.currentCalls.values.first else {
            return false
        }

//        let isActive = UIApplication.shared.applicationState == .active
        let event = AbtoPhoneEvent.callIncoming(call.internalId, call.displayName)
        
        performSegue(withIdentifier: "openCallView", sender: event)
        
        return true
    }
    
    func reloadImBadge() {
        guard let controller = self.viewControllers?[1] as? ImTableViewController else {
            return
        }

        let newImageCount = AppDelegate.shared.newImCount()
        controller.tabBarItem.badgeValue = newImageCount != 0 ? "\(newImageCount)" : nil
    }

}

extension MainTabBarController : UITabBarControllerDelegate {
    
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        
        let shouldHide = viewController is DialerViewController
        
        navigationController?.setNavigationBarHidden(shouldHide, animated: false)
    }
    
}
