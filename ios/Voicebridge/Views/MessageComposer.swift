import ContactsUI
import MessageUI
import SwiftUI

/// The system Messages sheet, prefilled. The user taps Send; Voicebridge never sends on its own.
struct MessageComposer: UIViewControllerRepresentable {
    let draft: Draft
    let onDone: () -> Void

    static var canSend: Bool { MFMessageComposeViewController.canSendText() }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = [draft.carer.phone]
        vc.body = draft.text
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            onDone()
        }
    }
}

/// The system contact picker: no Contacts permission needed; only the chosen person's name and number.
struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (Carer?) -> Void

    func makeUIViewController(context: Context) -> Presenter {
        let host = Presenter()
        host.coordinator = context.coordinator
        return host
    }

    func updateUIViewController(_ vc: Presenter, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    /// CNContactPickerViewController must be presented, not embedded.
    final class Presenter: UIViewController {
        var coordinator: Coordinator?
        private var shown = false
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !shown else { return }
            shown = true
            let picker = CNContactPickerViewController()
            picker.delegate = coordinator
            picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
            picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
            present(picker, animated: true)
        }
    }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (Carer?) -> Void
        init(onPick: @escaping (Carer?) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = contact.givenName.isEmpty ? (CNContactFormatter.string(from: contact, style: .fullName) ?? "") : contact.givenName
            let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
            onPick(name.isEmpty || phone.isEmpty ? nil : Carer(name: name, phone: phone))
        }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) { onPick(nil) }
    }
}
