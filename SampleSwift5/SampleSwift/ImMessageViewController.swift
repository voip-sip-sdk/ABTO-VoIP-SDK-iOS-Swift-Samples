//
//  ImMessageViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
fileprivate func < <T : Comparable>(lhs: T?, rhs: T?) -> Bool {
  switch (lhs, rhs) {
  case let (l?, r?):
    return l < r
  case (nil, _?):
    return true
  default:
    return false
  }
}

fileprivate func > <T : Comparable>(lhs: T?, rhs: T?) -> Bool {
  switch (lhs, rhs) {
  case let (l?, r?):
    return l > r
  default:
    return rhs < lhs
  }
}


class ImMessageViewController: UIViewController {
    
    @IBOutlet weak var contactAdressBar: UITextField!
    @IBOutlet weak var textView: UITextView!
    
    var isReadyToSent = false
    var isNew = false
    
    var imContact: String?
    var imText: String?
    
    init(contact: String, text: String) {
        imContact = contact
        imText = text
        isNew = false
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
    }
    
    init() {
        super.init(nibName: nil, bundle: nil)
        imContact = nil
        imText = nil
        isNew = true
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.setRightBarButton(UIBarButtonItem(title: "Send", style: .plain, target: self, action: #selector(ImMessageViewController.onButtonSend(_:))), animated: false)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if imContact?.count > 0 && imText?.count > 0 {
            textView.text = imText
            contactAdressBar.text = imContact
        } else {
            
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

extension ImMessageViewController : UITextViewDelegate {
        
    //MARK: UITextViewDelegate
    
    func textViewDidBeginEditing(_ textView: UITextView) {
        if !isNew {
            self.textView.text = ""
        }
        isNew = true
        textView.frame = CGRect(x: 20, y: 102, width: 280, height: 130)
    }
    
    func textViewDidEndEditing(_ textView: UITextView) {
        textView.frame = CGRect(x: 20, y: 102, width: 280, height: 130)
    }
}

extension ImMessageViewController : UITextFieldDelegate {
        
    //MARK: UITextViewDelegate
    
    func textFieldDidBeginEditing(_ textField: UITextField) {
        if !isNew {
            self.textView.text = ""
        }
        isNew = true
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        return textField.resignFirstResponder()
    }
}

extension ImMessageViewController {
        
    //MARK: Actions

    @IBAction func onButtonBack(_ sender: UIButton) {
        if contactAdressBar.isFirstResponder {
            contactAdressBar.resignFirstResponder()
        }
        if textView.isFirstResponder {
            textView.resignFirstResponder()
        }
    }
    
    @IBAction func onButtonSend(_ sender: UIBarButtonItem) {
        if isNew {
            if contactAdressBar.text!.isEmpty {
                contactAdressBar.becomeFirstResponder()
                return
            }
            if textView.text!.isEmpty {
                textView.becomeFirstResponder()
                return
            }
            
            let appDelegate = AppDelegate.shared
            guard let providerDelegate = appDelegate.providerDelegate else {
                return
            }

            if providerDelegate.abtoPhone.sendTextMessage(contactAdressBar.text!, withBody: textView.text) {
                let from = providerDelegate.abtoPhone.config().regUser ?? ""
                let to = contactAdressBar.text ?? ""
                let text = textView.text ?? ""
                let message = ImMessage(from: from, to: to, text: text, isRead: true)
                
                appDelegate.addMessage(message)
                appDelegate.storeIms()
            }
            navigationController?.popViewController(animated: true)
        } else {
            isNew = true
            sender.title = "Send"
            textView.text = ""
        }
    }
}
