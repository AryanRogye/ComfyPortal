//
//  EmailView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/30/26.
//

import SwiftUI

struct EmailView: View {
    let mailList: [Int: ResultResponse]
    @State private var selectedIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 8) {
                if mailList.isEmpty {
                    ContentUnavailableView(
                        "No Mail Found",
                        systemImage: "mail.stack",
                        description: Text("Scan To Retreive Mail")
                    )
                } else {
                    ForEach(mailList.sorted(by: { $0.key < $1.key }), id: \.key) { key, email in
                        VStack(alignment: .leading, spacing: 6) {
                            EmailRow(email: email, isExpanded: selectedIndex == key) {
                                toggleEmail(key)
                            }
                            if key != mailList.keys.max() {
                                Divider()
                            }
                        }
                    }
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .padding()
        }
    }

    private func toggleEmail(_ key: Int) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) {
            selectedIndex = selectedIndex == key ? nil : key
        }
    }
}

#Preview("Full EmailView") {
    EmailView(mailList: [
        1: .init(
            list: """
        Reminder: Your BIOS 110 Exam 2 is coming up next week. The exam will cover material from the most recent lecture units, assigned readings, lab activities, and concepts discussed during class. Please review the posted study materials, practice questions, lecture slides, and any Skill Builder activities before the exam. Additional information regarding the exam format and room assignment will be posted on Blackboard later this week. If you have questions about specific concepts, please bring them to class or office hours before the exam.
        """,
            senderEmail: "bios110@uic.edu"
        ),

        2: .init(
            list: """
        Thank you for taking the time to interview with Wolverine Trading. We enjoyed speaking with you and learning more about your background, technical experience, and interest in software engineering. The team is currently reviewing feedback from your technical interview and we wanted to provide an update regarding the next steps in our interview process. You should expect to hear from us soon with additional information. In the meantime, please feel free to reach out if you have any questions about the position, the engineering team, or the interview process.
        """,
            senderEmail: "recruiting@wolve.com"
        ),

        3: .init(
            list: """
        Hello Students, please see the information below regarding an upcoming undergraduate research opportunity. The IDEAL Institute for Data, Econometrics, Algorithms, and Learning will be hosting a multi-day Get Ready for Research workshop for undergraduate students interested in research involving computer science, data science, machine learning, economics, and related fields. Students will have the opportunity to meet researchers, learn about available research projects, and participate in activities designed to introduce undergraduate students to the research process. Registration is required and space may be limited, so interested students are encouraged to register as soon as possible.
        """,
            senderEmail: "cs-ugrad@uic.edu"
        ),

        4: .init(
            list: """
        Your order has shipped! Your package has left our distribution center and is currently in transit. Based on the latest carrier information, your package is expected to arrive Friday between 10:00 AM and 4:00 PM. You can track your shipment using the tracking link included below. Please note that estimated delivery times may change depending on weather conditions, carrier delays, or other unexpected circumstances. If your package has not arrived within two business days of the estimated delivery date, please contact customer support and we will be happy to assist you.
        """,
            senderEmail: "shipping@example.com"
        ),

        5: .init(
            list: """
        Hey, just wanted to check if you're still free this weekend. A few of us were thinking about getting food sometime Saturday evening and maybe hanging out afterward. We haven't decided exactly where we're going yet, but we're probably going to stay somewhere around the city so nobody has to drive too far. I think most people are free after around 6, but we're still figuring everything out. Let me know what time works for you and if there's anywhere specific you want to go. I'll probably make a group chat once everyone responds so we can actually figure out a plan.
        """,
            senderEmail: "friend@example.com"
        ),

        6: .init(
            list: """
        This is a reminder that your Fall 2026 graduation application is currently on file. Please continue monitoring your university email for important information regarding degree certification, commencement, diploma processing, and any remaining academic requirements. Students should review their degree audit and confirm that all required coursework is either completed or currently in progress. Final degree certification will occur after Fall 2026 grades have been submitted and reviewed. Additional commencement information, including arrival instructions and ceremony details, will be distributed closer to the event.
        """,
            senderEmail: "graduation@uic.edu"
        ),

        7: .init(
            list: """
        We noticed a recent sign-in to your account from a new device. The sign-in occurred today using Safari on macOS. If this was you, no action is required and you may safely ignore this message. If you do not recognize this activity, we strongly recommend reviewing your recent account activity, changing your password, and verifying that your account recovery information is up to date. For your security, never provide your password or verification codes in response to an email.
        """,
            senderEmail: "security@example.com"
        ),

        8: .init(
            list: """
        Hi everyone, just a quick update about next week's class. We will be finishing our current topic at the beginning of lecture before moving into the material for the next unit. Please make sure you complete the assigned reading before arriving because we will be spending a significant portion of class working through examples and discussing the material in small groups. I have also uploaded an optional practice worksheet that you may find useful when reviewing the material. You do not need to submit the worksheet, but I strongly recommend attempting the questions before looking at the posted solutions.
        """,
            senderEmail: "professor@uic.edu"
        )
    ])
}

#Preview("Empty EmailView") {
    EmailView(mailList: [:])
}

