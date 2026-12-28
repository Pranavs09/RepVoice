import Foundation

/// Offline snapshot of public recruit-constable physical requirements, not a certification engine.
struct PoliceAgency: Identifiable, Equatable {
    enum Assessment: String, CaseIterable { case popat = "POPAT", aprep = "A-PREP", prep = "PREP", pfa = "PFA Field", lefa = "LEFA", rncPFA = "PFA (RNC)", pare = "PARE", esap = "ESAP" }
    let id: String
    let name: String
    let region: String
    let assessment: Assessment
    let requirements: [String]
    let source: String
    var additionalSource: String? = nil
    /// Only a single comparable practice target; the app never infers an official pass.
    let practiceLabel: String?
    var displayName: String { "\(name) · \(region)" }
    static let checkedDate = "December 27, 2026"
    static let albertaSource = "https://www.lethbridgepolice.ca/join-our-team/police-officer/the-aprep/"
    static let albertaRequirements = ["Provincial A-PREP: pursuit/restraint circuit around 2:10 maximum; aim below 2:10 and confirm boundary wording with the recruiter.", "20 m progressive shuttle run: reach stage 7.", "Medical screening and clearance before testing; both performance components are required."]
    static let ontarioRequirements = ["Pursuit/restraint circuit: 2:37 or faster.", "20 m progressive shuttle run: complete stage 7.", "Both components are required; follow the agency's testing protocol."]
    static let all: [Self] = [
        .init(id: "nwpd", name: "New Westminster Police", region: "BC", assessment: .popat, requirements: ["POPAT: maximum 4:15 on the official course. NWPD requires its own test; other agency scores are not transferable."], source: "https://www.nwpolice.org/join-nwpd/police-officer/faqs/", practiceLabel: "POPAT timed portion"),
        .init(id: "vpd", name: "Vancouver Police", region: "BC", assessment: .popat, requirements: ["POPAT: 4:15 or faster."], source: "https://vpd.ca/join-us/recruiting/become-a-vancouver-police-officer/recruiting-process-for-police-officers/", practiceLabel: "POPAT timed portion"),
        .init(id: "surrey", name: "Surrey Police Service", region: "BC", assessment: .popat, requirements: ["POPAT: faster than 4:15, as stated on the recruit application page.", "Use the official recruit process and confirmed POPAT protocol for all other requirements."], source: "https://www.surreypolice.ca/recruits/application-process", practiceLabel: "POPAT timed portion"),
        .init(id: "delta", name: "Delta Police", region: "BC", assessment: .popat, requirements: ["Recruit applicants must pass the POPAT and a medical examination.", "The linked recruit requirements do not publish a numerical cutoff; confirm the current target with Delta recruiting."], source: "https://www.deltapolice.ca/joindpd/constable/requirements", practiceLabel: "POPAT timed portion"),
        .init(id: "victoria", name: "Victoria Police", region: "BC", assessment: .popat, requirements: ["Complete the timed stations within 4:15.", "400 m agility course, 80 lb push/pull, squat-thrust/vault; separately carry a 100 lb bag for 50 ft."], source: "https://www.vicpd.ca/Recruitment/popat", practiceLabel: "POPAT timed portion"),
        .init(id: "saanich", name: "Saanich Police", region: "BC", assessment: .popat, requirements: ["Recruit selection: 4:15 or faster; confirm boundary and validity with recruiting.", "Complete the required protocol including a separate 100 lb carry over 50 ft."], source: "https://joinspd.ca/popat-protocol/", additionalSource: "https://joinspd.ca/f-a-q/", practiceLabel: "POPAT timed portion"),
        .init(id: "calgary", name: "Calgary Police Service", region: "AB", assessment: .aprep, requirements: albertaRequirements, source: "https://join.calgarypolice.ca/process/a-prep/", additionalSource: albertaSource, practiceLabel: "A-PREP circuit practice"),
        .init(id: "edmonton", name: "Edmonton Police Service", region: "AB", assessment: .aprep, requirements: albertaRequirements + ["Edmonton states the A-PREP result is valid for six months."], source: "https://joineps.ca/events-resources/a-prep/", additionalSource: albertaSource, practiceLabel: "A-PREP circuit practice"),
        .init(id: "lethbridge", name: "Lethbridge Police Service", region: "AB", assessment: .aprep, requirements: ["Pursuit/restraint circuit: faster than 2:10, according to the agency page.", "20 m shuttle run: reach stage 7."], source: albertaSource, practiceLabel: "A-PREP circuit practice"),
        .init(id: "regina", name: "Regina Police Service", region: "SK", assessment: .popat, requirements: ["Recruitment POPAT: 4:45 target cutoff. Successful tests are required twice before college.", "Police College graduation requires a time below 4:15; that is a separate later standard."], source: "https://join.reginapolice.ca/popat/", practiceLabel: "POPAT timed portion"),
        .init(id: "saskatoon", name: "Saskatoon Police Service", region: "SK", assessment: .popat, requirements: ["Recruitment POPAT: complete the course within 4:45."], source: "https://join.saskatoonpolice.ca/info-session-testing/", practiceLabel: "POPAT timed portion"),
        .init(id: "toronto", name: "Toronto Police Service", region: "ON", assessment: .prep, requirements: ontarioRequirements, source: "https://www.tps.ca/careers/police-constable/", additionalSource: "https://www.tps.ca/services/frequently-asked-questions/", practiceLabel: "PREP circuit practice"),
        .init(id: "london", name: "London Police Service", region: "ON", assessment: .prep, requirements: ontarioRequirements, source: "https://www.londonpolice.ca/careers/constable/fitness-test/", practiceLabel: "PREP circuit practice"),
        .init(id: "winnipeg", name: "Winnipeg Police Service", region: "MB", assessment: .lefa, requirements: ["LEFA: four timed stations — 360 m run, agility, weighted stairs and mannequin drag. Published total limit: 4:20; run station: 2:30 or faster.", "Stairs with 50 lb then 70 lb; 165 lb mannequin over 24 m. Confirm the latest timing guide with recruiting.", "Certificate valid for one year and required before the panel interview. Confirm current timing with recruiting."], source: "https://www.winnipeg.ca/police/recruitment/hiring-process/police-constable", additionalSource: "https://www.winnipeg.ca/media/5644", practiceLabel: "LEFA circuit practice"),
        .init(id: "rnc", name: "Royal Newfoundland Constabulary", region: "NL", assessment: .rncPFA, requirements: ["PFA replaces PARE. Mandatory warm-up; 500 m run with a direction change.", "Fourteen 40 lb bag lifts to 1.4 m and lateral movement; three alternating loaded 50 m runs carrying 80 lb.", "10 lb seated wall-ball throw: minimum 2.8 m. The recruit page does not state all event time cutoffs; confirm with RNC recruiting."], source: "https://www.rnc.gov.nl.ca/join-the-rnc/cadet-training-program/stage-3-pfa/", practiceLabel: nil),
        .init(id: "fredericton", name: "Fredericton Police Force", region: "NB", assessment: .pare, requirements: ["Sponsorship applicants must pass PARE to police standards. The agency page does not give a numerical threshold; confirm the required time, loads and protocol with recruiting / Atlantic Police Academy."], source: "https://www.fredericton.ca/resident-services/public-safety/police-force/join-our-team", practiceLabel: "PARE practice"),
        .init(id: "montreal", name: "Service de police de la Ville de Montréal", region: "QC", assessment: .esap, requirements: ["Standardized physical abilities test (ESAP): evaluates muscular strength, cardiovascular endurance and balance. The public recruitment page does not publish numerical pass thresholds; confirm the current assessment with SPVM recruiting."], source: "https://spvm.qc.ca/fr/Pages/Emploi-Carriere", practiceLabel: nil),
        .init(id: "rcmp", name: "RCMP", region: "Canada", assessment: .pfa, requirements: ["Applicant PFA Field: pass all three events; applicants from September 15, 2026 must pass to proceed.", "Foot pursuit: 500 m in 2:30 or faster.", "Emergency assistance: 3:45 or faster. Lift a 20.5 kg bag 14 times to 1 m and once to 1.4 m; then three 50 m run / 50 m two-bag carry sequences.", "Seated 4.5 kg medicine-ball toss: at least 2.6 m.", "At least five minutes between assessed events. Depot uses a different assessment."], source: "https://www.rcmp.ca/en/careers-rcmp/police-officer-careers/police-fitness-assessment", additionalSource: "https://rcmp.ca/en/careers-rcmp/police-officer-careers/application-process/applicant-fitness-test-and-attribute-interview", practiceLabel: nil)
    ]
    static func resolve(_ value: String) -> Self {
        all.first { $0.id == value || $0.name == value } ?? all[0]
    }
    var practiceStorageKey: String { "repvoice.police.practice.\(id).v1" }
    var trainingFocus: String {
        switch assessment {
        case .popat, .pare: return "Agility, aerobic conditioning, controlled pushing/pulling and carries."
        case .aprep, .prep: return "Aerobic base, progressive shuttle pacing, strength and controlled changes of direction."
        case .pfa, .rncPFA: return "Aerobic intervals, lifting/carrying capacity and upper-body power fundamentals."
        case .lefa: return "Aerobic endurance, controlled agility, step-ups and comfortable carries."
        case .esap: return "General strength, cardiovascular endurance and balance; confirm the actual assessment with recruiting."
        }
    }
    func conditioningPlan(beginner: Bool) -> WorkoutPlan {
        var exercises = [Exercise(name: "Brisk walk / easy jog", prescription: beginner ? "8 minutes easy" : "12 minutes easy"),
                         Exercise(name: "Bodyweight squat", prescription: beginner ? "2 sets · 8 reps" : "3 sets · 10 reps"),
                         Exercise(name: "Incline push-up", prescription: beginner ? "2 sets · 6 reps" : "3 sets · 8 reps"),
                         Exercise(name: "Resistance-band row", prescription: beginner ? "2 sets · 8 reps" : "3 sets · 10 reps")]
        switch assessment {
        case .popat, .pare:
            exercises += [Exercise(name: "Side steps", prescription: "3 rounds · 30 seconds, controlled pace"), Exercise(name: "Light farmer carry", prescription: "2 sets · 30 seconds, comfortable load")]
        case .aprep, .prep:
            exercises += [Exercise(name: "Step-ups", prescription: "2 sets · 8 reps per side, low step"), Exercise(name: "Easy walk / jog intervals", prescription: "4 minutes, comfortable pace and gradual turns")]
        case .pfa, .rncPFA:
            exercises += [Exercise(name: "Light farmer carry", prescription: "2 sets · 30 seconds, comfortable load"), Exercise(name: "Light hip hinge", prescription: "2 sets · 8 reps, controlled technique")]
        case .lefa:
            exercises += [Exercise(name: "Step-ups", prescription: "2 sets · 8 reps per side, low step"), Exercise(name: "Light farmer carry", prescription: "2 sets · 30 seconds, comfortable load")]
        case .esap:
            exercises += [Exercise(name: "Supported single-leg balance", prescription: "2 sets · 20 seconds per side"), Exercise(name: "Easy walk", prescription: "4 minutes, comfortable pace")]
        }
        return WorkoutPlan(title: "\(name) · \(assessment.rawValue) prep", subtitle: "General conditioning · \(trainingFocus)", duration: beginner ? 20 : 30, icon: "figure.run", exercises: exercises, activityKind: .mixed)
    }
}
