//
//  ImTableViewController.swift
//
//  Copyright © 2026 ABTO Software. All rights reserved.
//

import UIKit

class ImTableViewController: UIViewController {

    let appDelegate = AppDelegate.shared

    @IBOutlet weak var tableView: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundView = UIImageView(image: UIImage(named: "Default"))

        NotificationCenter.default.addObserver(self, selector:#selector(onImStatusNotification(_:)), name: .AbtoPhoneEvent, object: nil)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tabBarController?.navigationItem.title = "IM"
        tabBarController?.navigationItem.setHidesBackButton(true, animated: false)
        tabBarController?.navigationItem.setRightBarButton(UIBarButtonItem(title: "New", style: .plain, target: self, action: #selector(onButtonNewIm(_:))), animated: true)
        tableView.reloadData()
        onNewImReceived()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

extension ImTableViewController {
    
    //MARK: Actions

    @IBAction func onRemoveMessage(_ sender: UIButton) {
        appDelegate.imMessages?.remove(at: sender.tag)
        appDelegate.storeIms()
        tableView.reloadData()
        
        NotificationCenter.default.post(name: .ImRemoveEvent, object: nil)
    }
    
    @IBAction func onButtonNewIm(_ sender: UIBarButtonItem) {
        let imController = storyboard?.instantiateViewController(withIdentifier: "ImMessage") as! ImMessageViewController
        self.navigationController?.pushViewController(imController, animated: true)
    }
}

extension ImTableViewController {

    //MARK: SDK wrapper events
    
    @objc func onImStatusNotification(_ notification: Notification) {
        guard let event = notification.object as? AbtoPhoneEvent, event.isImEvent() else {
            return
        }

        switch event {
        case .textMessageReceived(_, _, _):
            onNewImReceived()

        default:
            break
        }
    }
}

extension ImTableViewController : UITableViewDataSource {

    //MARK: - UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return appDelegate.imMessages!.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ImCell", for: indexPath) as! ImTableViewCell
        let message = appDelegate.imMessages![(indexPath as NSIndexPath).row]
        let isIncoming = !(message.from == appDelegate.providerDelegate?.abtoPhone.config().regUser)
        
        cell.title.text = isIncoming ? message.from : message.to
        cell.title.textColor = !message.isRead ? UIColor.red : (isIncoming ? UIColor.blue : UIColor.black)
        cell.removeButton.tag = (indexPath as NSIndexPath).row
        return cell
    }
}

extension ImTableViewController : UITableViewDelegate {

    //MARK: - UITableViewDelegate
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let message = appDelegate.imMessages![(indexPath as NSIndexPath).row]
        let isIncoming = !(message.from == appDelegate.providerDelegate?.abtoPhone.config().regUser)
        
        let contact = isIncoming ? message.from : message.to
        let text = message.text
        
        didSelectImWithContact(contact, andText: text)
        
        message.isRead = true
        
        appDelegate.storeIms()
        NotificationCenter.default.post(name: .ImRemoveEvent, object: nil)
    }
}

extension ImTableViewController {

        //MARK: Custom methods
    
    func didSelectImWithContact(_ contact: String, andText text: String) {
        appDelegate.storeIms()
        let imController = storyboard?.instantiateViewController(withIdentifier: "ImMessage") as! ImMessageViewController
        imController.imContact = contact
        imController.imText = text
        navigationController?.pushViewController(imController, animated: true)
    }

    func onNewImReceived() {
        tableView.reloadData()
    }
}
