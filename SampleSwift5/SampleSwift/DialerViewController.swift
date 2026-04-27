//
//  DialerViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

let AUDIO_BUTTON_TAG = 0
let VIDEO_BUTTON_TAG = 1

class DialerViewController: UIViewController, UITextFieldDelegate {

    @IBOutlet weak var textFeildSipNumber: SipNumberTextField!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationController?.setNavigationBarHidden(true, animated: false)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard "audioCall" == segue.identifier || "videoCall" == segue.identifier, let callController = segue.destination as? CallViewController else {
            return
        }

        callController.outgoingVideo = "videoCall" == segue.identifier
        callController.outgoingNumber = textFeildSipNumber.text
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        textFeildSipNumber.resignFirstResponder()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

extension DialerViewController {
    
    @IBAction func logingOff(_ sender: UIButton) {
        AppDelegate.shared.providerDelegate?.abtoPhone.unregister()
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        return textField.resignFirstResponder()
    }
}
