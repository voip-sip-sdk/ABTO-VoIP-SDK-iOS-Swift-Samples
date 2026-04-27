//
//  ProfileViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class ProfileViewController: UIViewController {

    @IBOutlet weak var usernameTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var domainTextField: UITextField!
    @IBOutlet weak var authIdTextField: UITextField!
    @IBOutlet weak var contactTextField: UITextField!
    
    override func viewDidLoad() {
        super.viewDidLoad()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tabBarController?.navigationItem.rightBarButtonItem = nil

        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()
        
        usernameTextField.text = config.regUser
        passwordTextField.text = config.regPassword
        authIdTextField.text = config.regAuthId
        contactTextField.text = config.displayName
        domainTextField.text = config.regDomain
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveSettings()
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        usernameTextField.resignFirstResponder()
        passwordTextField.resignFirstResponder()
        domainTextField.resignFirstResponder()
        authIdTextField.resignFirstResponder()
        domainTextField.resignFirstResponder()
    }
        
    func saveSettings() {
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()

        config.regUser = usernameTextField.text
        config.regPassword = passwordTextField.text
        config.regAuthId = authIdTextField.text
        config.displayName = contactTextField.text
        config.regDomain = domainTextField.text
        
        config.save(toUserDefaults: SETTINGS_KEY)
    }
}
