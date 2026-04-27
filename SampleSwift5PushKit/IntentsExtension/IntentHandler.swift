//
//  IntentHandler.swift
//
//  Copyright (c) 2026 Abto Software. All rights reserved.
//

import Intents
import Contacts

// As an example, this class is set up to handle Message intents.
// You will want to replace this or add other intents as appropriate.
// The intents you wish to handle must be declared in the extension's Info.plist.

// You can test your example integration by saying things to Siri like:
// "Send a message using <myApp>"
// "<myApp> John saying hello"
// "Search for messages in <myApp>"

class IntentHandler : INExtension {
    
    lazy var personProvider = IntentPersonProvider()
    
    override func handler(for intent: INIntent) -> Any {
        // This is the default implementation.  If you want different objects to handle different intents,
        // you can override this and return the handler you want for that particular intent.
        
        return self
    }
}

extension IntentHandler : INStartAudioCallIntentHandling {
    // MARK: - INStartAudioCallIntentHandling
    
    public func handle(intent: INStartAudioCallIntent, completion: @escaping (INStartAudioCallIntentResponse) -> Void) {
        let response: INStartAudioCallIntentResponse
        defer {
            completion(response)
        }
        
        // Ensure there is a person handle
        guard let contact = intent.contacts?.first, contact.personHandle != nil || IntentHandler.isNumber(value: contact.displayName) else {
            response = INStartAudioCallIntentResponse(code: .failure, userActivity: nil)
            return
        }
        
        let userActivity = NSUserActivity(activityType: String(describing: INStartAudioCallIntent.self))
        response = INStartAudioCallIntentResponse(code: .continueInApp, userActivity: userActivity)
    }
}

extension IntentHandler : INStartVideoCallIntentHandling {
    // MARK: - INStartVideoCallIntentHandling
    
    public func handle(intent: INStartVideoCallIntent, completion: @escaping (INStartVideoCallIntentResponse) -> Void) {
        let response: INStartVideoCallIntentResponse
        defer {
            completion(response)
        }
        
        // Ensure there is a person handle
        guard let contact = intent.contacts?.first, contact.personHandle != nil || IntentHandler.isNumber(value: contact.displayName) else {
            response = INStartVideoCallIntentResponse(code: .failure, userActivity: nil)
            return
        }
        
        let userActivity = NSUserActivity(activityType: String(describing: INStartVideoCallIntent.self))
        response = INStartVideoCallIntentResponse(code: .continueInApp, userActivity: userActivity)
    }
}

extension IntentHandler : INStartCallIntentHandling {
    // MARK: - INStartCallIntentHandling
    
    @available(iOSApplicationExtension 13.0, *)
    public func handle(intent: INStartCallIntent, completion: @escaping (INStartCallIntentResponse) -> Void) {
        let response: INStartCallIntentResponse
        defer {
            completion(response)
        }
        
        // Ensure there is a person handle
        guard let contact = intent.contacts?.first, contact.personHandle != nil || IntentHandler.isNumber(value: contact.displayName) else {
            response = INStartCallIntentResponse(code: .failure, userActivity: nil)
            return
        }
        
        let userActivity = NSUserActivity(activityType: String(describing: INStartCallIntent.self))
        response = INStartCallIntentResponse(code: .continueInApp, userActivity: userActivity)
    }
    
    @available(iOSApplicationExtension 13.0, *)
    public func confirm(intent: INStartCallIntent, completion: @escaping (INStartCallIntentResponse) -> Void) {
        let response: INStartCallIntentResponse
        defer {
            completion(response)
        }
        
        // Ensure there is a person handle
        guard let contact = intent.contacts?.first, contact.personHandle != nil || IntentHandler.isNumber(value: contact.displayName) else {
            response = INStartCallIntentResponse(code: .failure, userActivity: nil)
            return
        }
        
        let userActivity = NSUserActivity(activityType: String(describing: INStartCallIntent.self))
        response = INStartCallIntentResponse(code: .continueInApp, userActivity: userActivity)
    }
    
    @available(iOSApplicationExtension 13.0, *)
    func resolveContacts(for intent: INStartCallIntent, with completion: @escaping ([INStartCallContactResolutionResult]) -> Void) {
        let response: INStartCallContactResolutionResult
        defer {
            completion([response])
        }

        guard let contacts = intent.contacts else {
            response = .unsupported(forReason: .invalidHandle)
            return
        }
        
        // Guard that there is only 1 contact.
        guard contacts.count == 1 else {
            response = .unsupported(forReason: .multipleContactsUnsupported)
            return
        }

        guard let person = contacts.first else {
            response = .unsupported(forReason: .invalidHandle)
            return
        }
        
        if person.personHandle?.value != nil {
            response = .success(with: person)
            return
        }

        // Now we need to search the contacts for the user they specified.
        let contactsAuthorized = CNContactStore.authorizationStatus(for: .contacts) == .authorized
        guard contactsAuthorized else {
            response = .unsupported(forReason: .noContactFound)
            return
        }

        // CNContactsStore implementation to get a person from contacts.
        // See https://gist.github.com/quintonpryce/d69499bf40bdef208bd35d00aba188db
        let persons : [INPerson] = personProvider.getPersonsInContacts(person)

        // Guard that there are more than one contacts matching the person indicated by the user.
        guard persons.count > 0 else {
            response = .unsupported(forReason: .noContactFound)
            return
        }

        // If there is only one person in the users contacts.
        if persons.count == 1, let person = persons.first {
            response = .success(with: person)
            return
        }

        // There is multiple persons in this users contacts that match the name they provided.
        response = .disambiguation(with: persons)
    }
}

extension IntentHandler : INSendMessageIntentHandling {
    
    func confirm(intent: INSendMessageIntent, completion: @escaping (INSendMessageIntentResponse) -> Void) {
        // Verify user is authenticated and your app is ready to send a message.

        let userActivity = NSUserActivity(activityType: NSStringFromClass(INSendMessageIntent.self))
        let response = INSendMessageIntentResponse(code: .ready, userActivity: userActivity)
        completion(response)
    }

    // Handle the completed intent (required).
    func handle(intent: INSendMessageIntent, completion: @escaping (INSendMessageIntentResponse) -> Void) {
        // Implement your application logic to send a message here.

        let userActivity = NSUserActivity(activityType: NSStringFromClass(INSendMessageIntent.self))
        let response = INSendMessageIntentResponse(code: .failureRequiringAppLaunch, userActivity: userActivity)
        completion(response)
    }
    
    @available(iOSApplicationExtension 14.0, *)
    func resolveOutgoingMessageType(for intent: INSendMessageIntent, with completion: @escaping (INOutgoingMessageTypeResolutionResult) -> Void) {

        let response = INOutgoingMessageTypeResolutionResult.success(with: .outgoingMessageText)
        completion(response)
    }
}

extension IntentHandler {
    
    static func isNumber(value: String) -> Bool {
        let characters = CharacterSet.decimalDigits.inverted
        return !value.isEmpty && value.rangeOfCharacter(from: characters) == nil
    }
    
}

protocol ContactStoring {
    func enumerateContacts(with fetchRequest: CNContactFetchRequest, usingBlock block: @escaping (CNContact, UnsafeMutablePointer<ObjCBool>) -> Void) throws
}

extension CNContactStore: ContactStoring {}

class IntentPersonProvider {
    private let contactStore: ContactStoring

    /// 5 is the SiriKit standard number for asking the user to disambiguate options.
    private let maxNumberOfOptions = 5

    init(contactStore: ContactStoring = CNContactStore()) {
        self.contactStore = contactStore
    }

    /// Returns a list of contacts whose first or last name matches the person's display name. If that list has more than one entry, it is filtered by the exact name.
    ///
    /// Returns a maximum of 5 persons.
    func getPersonsInContacts(_ person: INPerson) -> [INPerson] {
        var contacts: [CNContact] = []

        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName) as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor
        ]
        
        CNContactFormatter.descriptorForRequiredKeys(for: .fullName)

        let personDisplayName = person.displayName.lowercased()

        do {
            try contactStore.enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ -> Void in
                guard !contact.phoneNumbers.isEmpty else { return }
                
                // We're very accepting of contacts, we will filter them out later if we need to shorten the matched list.

                let contactName = CNContactFormatter.string(from: contact, style: .fullName)

                if contactName?.containsIgnoringCase(personDisplayName) ?? false {
                    contacts.append(contact)
                } else {
                    for phone in contact.phoneNumbers {
                        if phone.value.stringValue == personDisplayName {
                            contacts.append(contact)
                            break
                        }
                    }
                }
            }

            if contacts.count == 0 {
                print("No matching contacts...")
            }
        } catch {
            assertionFailure("Unable to fetch contacts.")
        }

        contacts = filterContactsByExactName(contacts, for: person.displayName)

        let persons = createPersonsFromContacts(contacts, for: person.displayName)

        let personsWithoutDuplicates = removeDuplicateNumbers(persons)

        return Array(personsWithoutDuplicates.prefix(maxNumberOfOptions))
    }

    /// If we matched more than 1 contact we can try to thin the list by exact name.
    private func filterContactsByExactName(_ contacts: [CNContact], for displayName: String) -> [CNContact] {
        guard contacts.count >= 1 else { return contacts }

        // If we have more than one contact that matches both first and last name we use those contacts.
        let filteredContacts = contacts.filter {
            displayName.containsIgnoringCase($0.givenName) &&
                displayName.containsIgnoringCase($0.familyName)
        }

        // Guard that our filtered list has at least one contact.
        guard filteredContacts.count >= 1 else {
            return contacts
        }

        // If our filtered list had no contacts.
        return filteredContacts
    }

    private func removeDuplicateNumbers(_ persons: [INPerson]) -> [INPerson] {
        let removedDuplicatePhoneNumbers = persons.reduce([]) { personsWithoutDuplicates, nextPerson -> [INPerson] in
            // If the next person's handle is nil don't add the next person.
            guard let nextPersonPhoneNumber = nextPerson.personHandle?.value else {
                return personsWithoutDuplicates
            }

            // Get all phone numbers for personsWithoutDuplicates.
            let phoneNumbersWithoutDuplicates = getPhoneNumbers(personsWithoutDuplicates)

            // If phoneNumbersWithoutDuplicates contains the nextPerson's phone number do not append it to the reduce.
            guard !phoneNumbersWithoutDuplicates.contains(nextPersonPhoneNumber) else {
                return personsWithoutDuplicates
            }

            return personsWithoutDuplicates + [nextPerson]
        }

        return removedDuplicatePhoneNumbers
    }

    private func getPhoneNumbers(_ persons: [INPerson]) -> [String] {
        persons.compactMap { $0.personHandle?.value }
    }

    private func createPersonsFromContacts(_ contacts: [CNContact], for displayName: String) -> [INPerson] {
        let persons = contacts.flatMap { contact -> [INPerson] in
            let personHandles: [INPersonHandle] = contact.phoneNumbers.compactMap {
                INPersonHandle(value: $0.value.stringValue, type: .phoneNumber)
            }

            let persons = personHandles.compactMap { personHandle -> INPerson in
                INPerson(
                    personHandle: personHandle,
                    nameComponents: nil,
                    displayName: displayName,
                    image: nil, contactIdentifier: nil, customIdentifier: nil
                )
            }

            return persons
        }

        return persons
    }
}

private extension String {
    func containsIgnoringCase(_ string: String) -> Bool {
        lowercased().contains(string.lowercased())
    }
}
