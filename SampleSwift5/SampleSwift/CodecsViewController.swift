//
//  CodecsViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit
import AbtoVoipSDK

let audioTableViewTag = 0
let videoTableViewTag = 1

class CodecsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    
    @IBOutlet weak var codecsTableView: UITableView!

    var audioCodecInfo = [PhoneAudioVideoCodec]()
    var videoCodecInfo = [PhoneAudioVideoCodec]()
    var codecInfo = [PhoneAudioVideoCodec]()
    let config = AppDelegate.shared.providerDelegate?.abtoPhone.config()

    override func viewDidLoad() {
        super.viewDidLoad()
        
        for codecRawValue in (PhoneAudioVideoCodec.none.rawValue + 1)...PhoneAudioVideoCodec.count.rawValue {
            guard let codec = PhoneAudioVideoCodec(rawValue: codecRawValue) else {
                continue
            }
            
            switch AbtoPhoneConfig.codecType(codec) {
            case .audio:
                audioCodecInfo += [codec]
            case .video:
                videoCodecInfo += [codec]
            default:
                break
            }
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tabBarController!.navigationItem.setRightBarButton(UIBarButtonItem(title: "Reorder", style: .done, target: self, action: #selector(CodecsViewController.toggleEdit(_:))), animated: true)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        config?.save(toUserDefaults: SETTINGS_KEY)
    }
    
    @IBAction func toggleEdit(_ sender: UIBarButtonItem) {
        codecsTableView.setEditing(!codecsTableView.isEditing, animated: true)
        sender.title = codecsTableView.isEditing ? "Done" : "Reorder"
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if tableView.tag == audioTableViewTag {
            codecInfo = audioCodecInfo
            title = "Audio Codecs"
        } else {
            codecInfo = videoCodecInfo
            title = "Video codecs"
        }
        return codecInfo.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: "CodecCell", for: indexPath) as? MediaTableViewCell else {
            return UITableViewCell()
        }
        
        let codec = codecInfo[indexPath.row]
        cell.codecNameLabel.text = AbtoPhoneConfig.codecName(codec)
        cell.codecSwitch.isOn = config?.codecPriority(codec) != 0
        cell.codecSwitch.tag = codecInfo[indexPath.row].rawValue
        cell.showsReorderControl = true

        return cell
    }
    
    func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        return true
    }
    
    func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        codecInfo.insert(codecInfo[sourceIndexPath.row], at: destinationIndexPath.row)
        codecInfo.remove(at: sourceIndexPath.row)
        if let config = config {
            reorderCodecPriority(config)
        }
    }
    
    @IBAction func codecSwitched(_ sender: UISwitch) {
        guard let codec = PhoneAudioVideoCodec(rawValue: sender.tag), let config = config else {
            return
        }
        
        config.setCodecPriority(codec, priority: sender.isOn ? BASE_CODEC_PRIORITY : 0)
        reorderCodecPriority(config)
    }
    
    func reorderCodecPriority(_ config: AbtoPhoneConfig) {
        var value = BASE_CODEC_PRIORITY
        let enumerator = codecInfo.reversed()
        for codec in enumerator {
            if config.codecPriority(codec) >= BASE_CODEC_PRIORITY {
                config.setCodecPriority(codec, priority: value)
                value += 1
            }
        }
    }
}
