//
//  NetworkViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
import AbtoVoipSDK

class NetworkViewController: UIViewController {

    @IBOutlet weak var stunTextField: UITextField!
    @IBOutlet weak var proxyTextField: UITextField!
    @IBOutlet weak var srtpSwitch: UISwitch!
    @IBOutlet weak var transportSegmentControl: UISegmentedControl!
    
    override func viewDidLoad() {
        super.viewDidLoad()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tabBarController!.navigationItem.rightBarButtonItem = nil
        
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()
        stunTextField.text = config.stun
        proxyTextField.text = config.proxy
        srtpSwitch.isOn = config.enableSrtp
        transportSegmentControl.selectedSegmentIndex = config.signalingTransport.rawValue
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveSettings()
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        stunTextField.resignFirstResponder()
        proxyTextField.resignFirstResponder()
    }
    
    func saveSettings() {
        guard let provider = AppDelegate.shared.providerDelegate else {
            return
        }
        let config = provider.abtoPhone.config()

        config.stun = stunTextField.text
        config.proxy = proxyTextField.text

        config.enableSrtp = srtpSwitch.isOn
        config.enableProxy = (config.proxy?.count ?? 0 > 0)
        config.enableStun = (config.stun?.count ?? 0 > 0)

        config.signalingTransport = PhoneSignalingTransport(rawValue: transportSegmentControl.selectedSegmentIndex) ?? .udp
        
        config.save(toUserDefaults: SETTINGS_KEY)
    }
}
