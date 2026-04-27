//
//  MediaTableViewCell.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class MediaTableViewCell: UITableViewCell {

    @IBOutlet weak var codecNameLabel: UILabel!
    @IBOutlet weak var codecSwitch: UISwitch!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
    }
}
