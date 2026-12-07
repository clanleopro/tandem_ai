import '../models/company_dashboard_models.dart';

class CompanyDashboardMockData {
  CompanyDashboardMockData._();

  static CompanyProfile getInitialProfile() {
    return const CompanyProfile(
      id: 'comp_titan_001',
      name: 'Titan Heavy Rigging & Lifting Corp',
      industry: 'Industrial Heavy Lift, Offshore & Transport',
      email: 'contact@titanheavy.com',
      phone: '+1 (555) 392-1084',
      address: '400 Marine Terminal Blvd, Suite 800, Houston, TX 77002',
      adminName: 'Divya Admin',
      adminEmail: 'tandem.company.demo@gmail.com',
      adminRole: 'Company Admin',
    );
  }

  // static List<CompanyEngineer> getInitialEngineers() {
  //   return [
  //     CompanyEngineer(
  //       id: 'eng_01',
  //       name: 'Divya Admin',
  //       email: 'tandem.company.demo@gmail.com',
  //       phone: '+1 (555) 392-1085',
  //       discipline: 'Chief Rigging Operations Director',
  //       role: 'Company Admin',
  //       isActive: true,
  //       createdAt: DateTime(2026, 1, 10),
  //       assignedProjectIds: const ['proj_01', 'proj_04'],
  //     ),
  //     CompanyEngineer(
  //       id: 'eng_02',
  //       name: 'Marcus Vance',
  //       email: 'marcus.vance@titanheavy.com',
  //       phone: '+1 (555) 482-9012',
  //       discipline: 'Senior Structural Lifting Engineer',
  //       role: 'Engineer',
  //       isActive: true,
  //       createdAt: DateTime(2026, 2, 14),
  //       assignedProjectIds: const ['proj_01', 'proj_02'],
  //     ),
  //     CompanyEngineer(
  //       id: 'eng_03',
  //       name: 'Elena Rostova',
  //       email: 'elena.rostova@titanheavy.com',
  //       phone: '+1 (555) 781-4432',
  //       discipline: 'Rigging Compliance & Safety Inspector',
  //       role: 'Engineer',
  //       isActive: true,
  //       createdAt: DateTime(2026, 3, 22),
  //       assignedProjectIds: const ['proj_01', 'proj_03'],
  //     ),
  //     CompanyEngineer(
  //       id: 'eng_04',
  //       name: 'Kenji Takahashi',
  //       email: 'kenji.t@titanheavy.com',
  //       phone: '+1 (555) 604-3211',
  //       discipline: 'Heavy Transport & SPMT Specialist',
  //       role: 'Engineer',
  //       isActive: true,
  //       createdAt: DateTime(2026, 4, 5),
  //       assignedProjectIds: const ['proj_02'],
  //     ),
  //     CompanyEngineer(
  //       id: 'eng_05',
  //       name: 'Sarah Jenkins',
  //       email: 'sarah.j@titanheavy.com',
  //       phone: '+1 (555) 912-7740',
  //       discipline: 'Naval Architect & Marine Rigging',
  //       role: 'Engineer',
  //       isActive: true,
  //       createdAt: DateTime(2026, 5, 18),
  //       assignedProjectIds: const ['proj_03'],
  //     ),
  //     CompanyEngineer(
  //       id: 'eng_06',
  //       name: 'Robert Sterling',
  //       email: 'robert.s@titanheavy.com',
  //       phone: '+1 (555) 880-1299',
  //       discipline: 'Lead Rigging Field Engineer',
  //       role: 'Engineer',
  //       isActive: false, // inactive demonstration
  //       createdAt: DateTime(2026, 1, 20),
  //       assignedProjectIds: const [],
  //     ),
  //   ];
  // }

  static List<CompanyProject> getInitialProjects() {
    return [
      CompanyProject(
        id: 'proj_01',
        name: 'Turbine Generator Dual Lift',
        description: 'Critical tandem crane lift of 420-ton gas turbine onto foundation plinth. LOLER 1998 compliance check.',
        status: 'Active',
        assignedEngineerIds: const ['eng_01', 'eng_02', 'eng_03'],
        reportCount: 2,
        updatedAt: DateTime(2026, 11, 6),
      ),
      CompanyProject(
        id: 'proj_02',
        name: 'Barge Offload & SPMT Transport',
        description: 'Roll-on/roll-off barge transfer using 48-axle SPMT configuration with ballast compensation analysis.',
        status: 'In Review',
        assignedEngineerIds: const ['eng_02', 'eng_04'],
        reportCount: 1,
        updatedAt: DateTime(2026, 11, 4),
      ),
      CompanyProject(
        id: 'proj_03',
        name: 'Bridge Truss Replacement Phase 2',
        description: 'Night-time modular truss placement using dual crawler cranes over active railway corridor.',
        status: 'Draft',
        assignedEngineerIds: const ['eng_03', 'eng_05'],
        reportCount: 1,
        updatedAt: DateTime(2026, 10, 29),
      ),
      CompanyProject(
        id: 'proj_04',
        name: 'Subsea Manifold Rigging Check',
        description: 'Deepwater lifting bridle verification, 4-point pad eye loads, and dynamic amplification factor audit.',
        status: 'Completed',
        assignedEngineerIds: const ['eng_01'],
        reportCount: 1,
        updatedAt: DateTime(2026, 10, 15),
      ),
    ];
  }

  static List<CompanyAuditReport> getInitialReports() {
    return [
      CompanyAuditReport(
        id: 'rep_01',
        title: 'Turbine Dual Lift Plan vs LOLER 1998 Standards',
        projectId: 'proj_01',
        projectName: 'Turbine Generator Dual Lift',
        assignedEngineerId: 'eng_03',
        assignedEngineerName: 'Elena Rostova',
        generatedAt: DateTime(2026, 11, 6, 14, 30),
        aiOutcome: AiOutcome.reviewRequired,
        humanReviewStatus: HumanReviewStatus.awaitingReview,
        summary: 'Preliminary AI document review completed against LOLER 1998 site appointed person guidelines. The lift plan contains 2 potential deviations that require certified engineer validation prior to lift execution.',
        findings: const [
          ReportFinding(
            id: 'F-01',
            title: 'Sling Included Angle Exceeds Recommended 60°',
            severity: 'critical',
            standardName: 'LOLER 1998 Regulations (UK HSE)',
            standardPage: 'Page 14, Sec 4.2',
            planPage: 'Drawing Sheet 3',
            description: 'Lift plan specifies a 72° included angle between main spreader bar and turbine trunnions, increasing sling tension by 38% above vertical WLL.',
            suggestedAction: 'Extend sling lengths or widen spreader beam to maintain sling angle strictly under 60°.',
          ),
          ReportFinding(
            id: 'F-02',
            title: 'Outrigger Ground Bearing Matting Assessment',
            severity: 'high',
            standardName: 'ADNOC Lifting Equipment Protocol',
            standardPage: 'Page 22, Sec 6.1',
            planPage: 'Page 9',
            description: 'Assumed soil bearing capacity of 250 kN/m² without geotechnical compaction certificate attached to lifting documentation.',
            suggestedAction: 'Require certified plate load test documentation prior to crane outrigger setup.',
          ),
        ],
        sourceReferences: const [
          'LOLER_1998_Lifting_Regulations.pdf',
          'ADNOC_Lifting_Equip_Protocol.pdf',
        ],
        recommendations: const [
          'Appointed Person (AP) must sign off sling tension recalculations.',
          'Verify outrigger hardwood timber matting dimensions against actual maximum pad loads.',
          'Conduct pre-lift tool box talk covering tandem slew synchronisation.',
        ],
        limitations: const [
          'Analysis based on OCR extracted drawing text and notes. Vector diagram geometry was inferred.',
          'Physical shackle and wire rope test certificates must be physically verified by QA/QC.',
        ],
      ),
      CompanyAuditReport(
        id: 'rep_02',
        title: 'Rigging Geometry & Sling Tension Analysis',
        projectId: 'proj_01',
        projectName: 'Turbine Generator Dual Lift',
        assignedEngineerId: 'eng_02',
        assignedEngineerName: 'Marcus Vance',
        generatedAt: DateTime(2026, 11, 5, 11, 15),
        aiOutcome: AiOutcome.reviewRequired,
        humanReviewStatus: HumanReviewStatus.inReview,
        summary: 'Cross-check of secondary bridle tension calculations against ASME B30.9 and site appointed person requirements. 1 item under active engineering review.',
        findings: const [
          ReportFinding(
            id: 'F-03',
            title: 'Dynamic Amplification Factor (DAF) Ambiguity',
            severity: 'medium',
            standardName: 'ASME B30.9 Slings',
            standardPage: 'Page 31',
            planPage: 'Calculation Sheet 2',
            description: 'DAF of 1.10 utilized for onshore tandem pick without justification for wind gust allowance above 15 m/s.',
            suggestedAction: 'Increase DAF to 1.15 or lower allowable operating wind limit to 10 m/s.',
          ),
        ],
        sourceReferences: const ['ASME_B30_9_Slings_Standard.pdf'],
        recommendations: const ['Verify anemometer placement at boom tip.'],
        limitations: const [
          'Dynamic load simulations require manufacturer boom deflection charts.',
        ],
      ),
      CompanyAuditReport(
        id: 'rep_03',
        title: 'SPMT Ground Bearing & Ballast Assessment',
        projectId: 'proj_02',
        projectName: 'Barge Offload & SPMT Transport',
        assignedEngineerId: 'eng_04',
        assignedEngineerName: 'Kenji Takahashi',
        generatedAt: DateTime(2026, 11, 4, 16, 45),
        aiOutcome: AiOutcome.noIssuesFound,
        humanReviewStatus: HumanReviewStatus.reviewed,
        summary: 'Comprehensive verification of barge tidal curves, SPMT axle loadings (16.2 tons/axle), and ramp transition plates. All parameters comply with DNV-ST-N001 marine warranty standards.',
        findings: const [],
        sourceReferences: const [
          'DNV_ST_N001_Marine_Operations.pdf',
          'SPMT_Operational_Handbook.pdf',
        ],
        recommendations: const [
          'Maintain real-time telemetry link between barge ballast control and transporter operator.',
        ],
        limitations: const [
          'Wave swell conditions assume sheltered harbor basin under 0.3m significant wave height.',
        ],
      ),
      CompanyAuditReport(
        id: 'rep_04',
        title: 'Bridge Truss Tandem Crane Outrigger Loads',
        projectId: 'proj_03',
        projectName: 'Bridge Truss Replacement Phase 2',
        assignedEngineerId: 'eng_05',
        assignedEngineerName: 'Sarah Jenkins',
        generatedAt: DateTime(2026, 10, 29, 09, 20),
        aiOutcome: AiOutcome.insufficientInformation,
        humanReviewStatus: HumanReviewStatus.awaitingReview,
        summary: 'The uploaded lift plan is missing crane boom tip clearances and underground utility scans for the southern crane pad location. Full audit cannot be completed without supplemental drawings.',
        findings: const [
          ReportFinding(
            id: 'F-04',
            title: 'Missing Underground Utility Clearance Map',
            severity: 'critical',
            standardName: 'Network Rail Lifting Safety Standard',
            standardPage: 'Sec 2.4',
            planPage: 'N/A (Missing)',
            description: 'Subsurface survey for high voltage signaling cables beneath Crane B outrigger pads is omitted from submission pack.',
            suggestedAction: 'Upload GPR (Ground Penetrating Radar) scan before proceeding with lift approval.',
          ),
        ],
        sourceReferences: const ['Network_Rail_Safety_Code.pdf'],
        recommendations: const [
          'Request revised package from civils contractor.',
        ],
        limitations: const [
          'Audit incomplete pending receipt of underground survey.',
        ],
      ),
      CompanyAuditReport(
        id: 'rep_05',
        title: 'Subsea Pad-Eye Welding & Shackle Verification',
        projectId: 'proj_04',
        projectName: 'Subsea Manifold Rigging Check',
        assignedEngineerId: 'eng_01',
        assignedEngineerName: 'Divya Admin',
        generatedAt: DateTime(2026, 10, 15, 13, 00),
        aiOutcome: AiOutcome.noIssuesFound,
        humanReviewStatus: HumanReviewStatus.reviewed,
        summary: 'Verification of 120-ton padeye geometry, weld throat thicknesses, and Crosby G2130 shackle sizing against DNV-GL-RP-0005. Complete alignment with offshore safety standards.',
        findings: const [],
        sourceReferences: const ['DNV_GL_RP_0005_Padeye_Design.pdf'],
        recommendations: const [
          'Retain NDT ultrasonic weld test records in project file.',
        ],
        limitations: const [
          'Standard text review only; ultrasonic testing records reviewed via summary table.',
        ],
      ),
    ];
  }
}
