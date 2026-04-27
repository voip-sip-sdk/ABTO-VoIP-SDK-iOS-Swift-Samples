//
//  Global.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

func applicationDelegate() -> AppDelegate {
    return UIApplication.shared.delegate as! AppDelegate
}

func RGBA(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat) -> UIColor {
    return UIColor(red: CGFloat(r) / CGFloat(255), green: CGFloat(g) / CGFloat(255), blue: CGFloat(b) / CGFloat(255), alpha: a)
}

func RGB(_ r: Int, _ g: Int, _ b: Int) -> UIColor {
    return UIColor(red: CGFloat(r) / CGFloat(255), green: CGFloat(g) / CGFloat(255), blue: CGFloat(b) / CGFloat(255), alpha: 1.0)
}
