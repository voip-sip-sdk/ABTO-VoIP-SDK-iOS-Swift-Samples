//
//  SipNumberTextField.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class SipNumberTextField: UITextField {
    
    override func textRect(forBounds bounds: CGRect) -> CGRect {
        return bounds.insetBy(dx: 15, dy: 0)
    }
    
    override func editingRect(forBounds bounds: CGRect) -> CGRect {
        return bounds.insetBy(dx: 15, dy: 0)
    }
}
