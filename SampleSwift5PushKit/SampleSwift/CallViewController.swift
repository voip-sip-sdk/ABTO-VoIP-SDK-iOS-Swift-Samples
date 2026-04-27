//
//  CallViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class CallViewController: UIViewController, UITextFieldDelegate {
    
    @IBOutlet weak var labelRemoteParty: UILabel!
    @IBOutlet weak var labelStatus: UILabel!
    @IBOutlet weak var labelRecording: UILabel!
    @IBOutlet weak var imageViewRemoteVideo: UIImageView!
    @IBOutlet weak var imageViewLocalVideo: UIImageView!
    @IBOutlet weak var buttonAnswerAudio: UIButton!
    @IBOutlet weak var buttonAnswerVideo: UIButton!
    @IBOutlet weak var buttonDecline: UIButton!
    @IBOutlet weak var buttonHangup: UIButton!
    @IBOutlet weak var buttonSwitchCamera: UIButton!
    @IBOutlet weak var buttonActions: UIButton!
    @IBOutlet weak var buttonStopVideo: UIButton!
    @IBOutlet weak var textFieldDtmf: UITextField!
    @IBOutlet weak var viewIncomingCall: UIView!

    @IBOutlet weak var viewVideoCallInfo: UIView!
    @IBOutlet weak var viewAudioCallInfo: UIView!

    var outgoingNumber: String?
    var outgoingDisplayName: String?
    var outgoingVideo: Bool = false
    private var dtmfLen = 0
    
    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector:#selector(onCallStatusNotification(_:)), name: .AbtoPhoneEvent, object: nil)

        if let provider = AppDelegate.shared.providerDelegate, let number = outgoingNumber {
            _ = provider.startCall(number, isVideo: outgoingVideo, displayName: outgoingDisplayName)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        if let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first {
            updateViewsForCall(call)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first {
            viewAudioCallInfo.isHidden = call.isVideo
        }
        textFieldDtmf.isHidden = true
        textFieldDtmf.resignFirstResponder()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

extension CallViewController {
    
    //MARK: Actions

    @IBAction func onButtonClick(_ sender: UIButton) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first else {
            return
        }
        
        if buttonAnswerAudio == sender {
            call.isVideo = false
            provider.answerCall(call)
        } else if buttonAnswerVideo == sender {
            provider.answerCall(call)
        } else if buttonDecline == sender || buttonHangup == sender {
            provider.endCall(call)
        }
    }
    
    @IBAction func stopResumeVideo(_ sender: UIButton) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first else {
            return
        }

        call.toggleVideoSend()
        sender.isSelected = !call.isSendingVideo
    }
    
    @IBAction func switchCamera(_ sender: UIButton) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first else {
            return
        }
        
        provider.switchCamera(call, toFront: sender.isSelected)
        sender.isSelected = !provider.frontCamera
    }

    @IBAction func editingChanged(_ sender: UITextField) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first,
              let currentDtmfText = sender.text else {
            return
        }
        
        let len = currentDtmfText.count
        if len > dtmfLen {
            provider.sendDtmfInCall(call, dtmf: String(currentDtmfText.suffix(1)))
        }
        dtmfLen = len
    }
    

    @IBAction func onActionsClick(_ sender: UIButton) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first else {
            return
        }

        let alertController = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)

        let actionAudioRoute = UIAlertAction(title: ACTION_AUDIO_ROUTE, style: .default) { action in
            let actionsheet = UIAlertController(title: AUDIO_ROUTE_DIALOG_HEADER, message: AUDIO_ROUTE_DIALOG_MESSAGE, preferredStyle: .actionSheet)

            let actionBluetooth = UIAlertAction(title: ACTION_ROUTE_BLUETOOTH, style: .default) { (alertAction: UIAlertAction!) -> Void in
                provider.abtoPhone.setBluetoothOn(true)
            }
            let actionSpeaker = UIAlertAction(title: ACTION_ROUTE_SPEAKER, style: .default) { (alertAction: UIAlertAction!) -> Void in
                provider.abtoPhone.setSpeakerphoneOn(true)
            }
            let actionInternal = UIAlertAction(title: ACTION_ROUTE_INTERNAL, style: .default) { (alertAction: UIAlertAction!) -> Void in
                // To route into internal/headset output use either setBluetoothOn or setSpeakerphoneOn with false argument
//                provider.abtoPhone.setBluetoothOn(false)
                provider.abtoPhone.setSpeakerphoneOn(false)
            }
            let cancel = UIAlertAction(title: ACTION_CANCEL, style: .destructive, handler: nil)

            actionsheet.addActions([actionBluetooth, actionSpeaker, actionInternal, cancel])
            
            self.present(actionsheet, animated: true, completion: nil)
        }
        let actionHoldCall = UIAlertAction(title: call.isLocalHold ? ACTION_RESUME_CALL : ACTION_HOLD_CALL, style: .default) { (alertAction: UIAlertAction!) -> Void in
            provider.holdResumeCall(call)
        }
        let actionSendDtmf = UIAlertAction(title: ACTION_OPEN_DTMF, style: .default) { (alertAction: UIAlertAction!) -> Void in
            UIView.animate(withDuration: 0.5, animations: {
                self.viewAudioCallInfo.isHidden = true
                self.viewVideoCallInfo.isHidden = true
                self.textFieldDtmf.isHidden = false
            })
            self.textFieldDtmf.becomeFirstResponder()
        }
        let actionTransferCall = UIAlertAction(title: ACTION_TRANSFER_CALL, style: .default) { (alertAction: UIAlertAction!) -> Void in
            let alert = UIAlertController(title: TRANSFER_CALL_DIALOG_HEADER, message: TRANSFER_CALL_DIALOG_MESSAGE, preferredStyle: .alert)
            let actionOk = UIAlertAction(title: "OK", style: .default, handler: { (alertAction: UIAlertAction!) -> Void in
                alert.dismiss(animated: true, completion: nil)
                
                guard let number = alert.textFields?.first?.text, !number.isEmpty else {
                    return
                }
                
                provider.transferCall(call, toContact: number)
            })
            let cancel = UIAlertAction(title: ACTION_CANCEL, style: .default, handler: { (alertAction: UIAlertAction!) -> Void in
                alert.dismiss(animated: true, completion: nil)
            })
            alert.addTextField(configurationHandler: { (textField: UITextField!) -> Void in
                textField.placeholder = "number"
                textField.isSecureTextEntry = false
            })
            alert.addActions([actionOk, cancel])
            self.present(alert, animated: true, completion: nil)
        }
        let actionRecording = UIAlertAction(title: call.isRecordingCall ? ACTION_STOP_RECORDING : ACTION_START_RECORDING, style: .default) { (alertAction: UIAlertAction!) -> Void in
            if call.isRecordingCall {
                provider.stopRecordingCall(call)
            } else {
                let locale = Locale(identifier: "en_US_POSIX")
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy_MM_dd_HH_mm_ss"
                formatter.locale = locale
                let filename = "\(FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).last!.path)/rec_\(call.callHandle)_\(formatter.string(from: Date())).wav"
                _ = provider.startRecordingCall(call, filename: filename)
            }
        }
        let cancel = UIAlertAction(title: ACTION_CANCEL, style: .destructive, handler: nil)
        alertController.addActions([actionAudioRoute, actionHoldCall, actionSendDtmf, actionTransferCall, actionRecording, cancel])
        present(alertController, animated: true, completion: nil)
    }
    
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        return textField.resignFirstResponder()
    }
}

extension CallViewController {
        
    //MARK: Custom methods

    func updateViewsForCall(_ call: AbtoCall) {
        if call.isErrorCall {
            labelStatus.text = "Call error"
        } else if call.isEnded {
            labelStatus.text = "Call finished"
        } else if call.isConnected {
            labelStatus.text = "Call in progress"
        } else {
            if call.isOutgoing {
                labelStatus.text = call.isVideo ? "Outgoing video call" : "Outgoing audio call"
            } else {
                labelStatus.text = call.isVideo ? "Incoming video call" : "Incoming audio call"
            }
        }

        if !call.isConnected || call.isEnded {
            buttonActions.isHidden = true

            buttonSwitchCamera.isHidden = true
            buttonStopVideo.isHidden = true

            imageViewRemoteVideo.isHidden = true
            imageViewLocalVideo.isHidden = true
        } else {
            if call.isVideo {
                call.setVideoViews(localView: imageViewLocalVideo, remoteView: imageViewRemoteVideo)

                imageViewRemoteVideo.isHidden = false
                imageViewLocalVideo.isHidden = false
                
                buttonSwitchCamera.isHidden = false
                buttonStopVideo.isHidden = false
            } else {
                buttonSwitchCamera.isHidden = true
                buttonStopVideo.isHidden = true
            }
        }
        
        if call.isVideo {
            viewVideoCallInfo.isHidden = call.isConnected && !call.isEnded
            viewAudioCallInfo.isHidden = true
        } else {
            viewVideoCallInfo.isHidden = true
            viewAudioCallInfo.isHidden = false
        }

        buttonHangup.isHidden = (!call.isConnected && !call.isOutgoing) || call.isEnded
        buttonActions.isHidden = !call.isConnected && call.alertingStatus != 183

        labelRemoteParty.text = call.displayName.count > 0 ? call.displayName : call.callHandle
        viewIncomingCall.isHidden = call.isConnected || call.isOutgoing
        buttonAnswerVideo.isHidden = !call.isVideo
    }
}

extension CallViewController {

    //MARK: SDK wrapper events

    @objc func onCallStatusNotification(_ notification: Notification) {
        guard let provider = AppDelegate.shared.providerDelegate, let call = provider.currentCalls.values.first,
              let event = notification.object as? AbtoPhoneEvent, event.isCallEvent() else {
            return
        }

        switch event {
        case .callAlerting(_, _):
            fallthrough

        case .callHold(_, _):
            fallthrough

        case .callDisconnected(_, _, _):
            fallthrough

        case .callConnected(_, _):
            updateViewsForCall(call)

        default:
            break
        }
    }
}
