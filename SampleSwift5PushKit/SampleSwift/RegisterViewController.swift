//
//  RegisterViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class RegisterViewController: UIViewController, UITextFieldDelegate {
    
    @IBOutlet weak var activityIndicatorView: UIView!
    @IBOutlet weak var name: UITextField!
    @IBOutlet weak var password: UITextField!
    @IBOutlet weak var domain: UITextField!
    @IBOutlet weak var buttonEnter: UIButton!
    
    //MARK: ViewController Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        refreshFields()
        
        if UserDefaults.standard.bool(forKey: AUTOLOGIN_KEY) {
            sipRegisterOnServer(true)
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)

        NotificationCenter.default.addObserver(self, selector:#selector(onRegisterNotification(_:)), name: .AbtoPhoneEvent, object: nil)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        refreshFields()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: false)

        NotificationCenter.default.removeObserver(self)
    }
    
    override var shouldAutorotate : Bool {
        let orientation = UIApplication.shared.statusBarOrientation
        return orientation == .portrait
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        name.resignFirstResponder()
        password.resignFirstResponder()
        domain.resignFirstResponder()
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "registered" || segue.identifier == "autologin" {
            let transition: CATransition = CATransition()
            transition.duration = 0.5
            transition.timingFunction = CAMediaTimingFunction(name: .easeIn)
            transition.type = .fade
            navigationController?.view.layer.add(transition, forKey: "kCATransition")
        }
        
    }
}

extension RegisterViewController {

    //MARK: Actions
    
    @IBAction func enterClick(_ sender: UIButton) {
        guard domain.text?.count ?? 0 > 0, name.text?.count ?? 0 > 0 else {
            let requiredFieldsAreEmpty = UIAlertController.createAlert(title: "Required fields are empty", message: "Please fill in Domain and Username fields")
            present(requiredFieldsAreEmpty, animated: true, completion: nil)
            return
        }
        
        saveChanges()

        sipRegisterOnServer(false)
    }
    
    @IBAction func settingsClick(_ sender: UIButton) {
        saveChanges()
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        return textField.resignFirstResponder()
    }
}

extension RegisterViewController {

    //MARK: SDK wrapper events

    @objc func onRegisterNotification(_ notification: Notification) {
        guard let event = notification.object as? AbtoPhoneEvent, event.isRegisterEvent() else {
            return
        }

        self.activityIndicatorView.isHidden = true

        switch event {
        case .registerSuccess(_):
            print("onConnectionStatusNotification reg success")
            UserDefaults.standard.set(true, forKey: AUTOLOGIN_KEY)
            performSegue(withIdentifier: "registered", sender: nil)

        case let .registerFailed(_, code, status):
            print("onConnectionStatusNotification reg failed: \(code) - \(status)")
            let failInfo = UIAlertController.createAlert(title: "Register failed", message: "\(code): \(status)")
            present(failInfo, animated: true, completion: nil)

            DispatchQueue.main.async() {
                AppDelegate.shared.providerDelegate?.abtoPhone.unregister()
            }

        case .unregister(_):
            print("onConnectionStatusNotification unregister")

        case let .remoteAlerting(_, code):
            print("onConnectionStatusNotification alerting: \(code)")

        default:
            break
        }
    }
}

extension RegisterViewController {

    //MARK: Custom methods
    
    func saveChanges() {
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()
        config.regUser = name.text
        config.regPassword = password.text
        config.regDomain = domain.text
        config.enableRingBackTone = true
        config.enableRingTone = false
        config.handleAudioSession = false
        config.handleRingtoneSession = false
        config.enableTLSVerifyServer = false
        config.save(toUserDefaults: SETTINGS_KEY)
    }
    
    func refreshFields() {
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()
        name.text = config.regUser
        password.text = config.regPassword
        domain.text = config.regDomain
    }
    
    func sipRegisterOnServer(_ autologin: Bool) {
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let phone = provider.abtoPhone
    
        if let token = provider.voipToken {
            // general RFC8599
//            let voip_provider = "apns" // general RFC8599
//            let voip_token = "\(token)"
//            let app_teamId = "<developer team ID>"
//            let app_bundleId = "<app bundle identifier>"
//            let app_id = "\(app_teamId).\(app_bundleId).voip" // use voip sufix for PushKit Pushes

            // Flexisip RFC8599 config
//            let voip_provider = "apns" // Flexisip Production
            let voip_provider = "apns.dev" // Flexisip Development
            let voip_token = "\(token):voip" // Flexisip Push
            let app_teamId = "P92246K65C"
            let app_bundleId = "com.abto.voipsipsdk.push"
            let app_id = "\(app_teamId).\(app_bundleId).voip" // use voip sufix for PushKit Pushes
            
            phone.config().contactDetailsUri = ";pn-provider=\(voip_provider);pn-param=\(app_id);pn-prid=\(voip_token)"
        }

        if phone.finalizeConfiguration() {
            if phone.config().regExpirationTime == 0 {
                performSegue(withIdentifier: "registered", sender: nil)
            } else {
                if autologin {
                    performSegue(withIdentifier: "autologin", sender: nil)
                } else {
                    activityIndicatorView.isHidden = false
                }
            }
        }
    }
}
