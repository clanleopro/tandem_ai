/// Centralized application strings.
/// Preserves exact text, spelling, and capitalization from existing screens.
class AppStrings {
  AppStrings._();

  static const String appTitle =
      'Tandem | Rigging & Lift Plan Standards Verification';
  static const String appName = 'Tandem';
  static const String engineVersion = 'Tandem Verification Engine v2.4';

  // Auth
  static const String signIn = 'Sign In';
  static const String getStarted = 'Get Started';
  static const String loginOrSignup = 'Login Or Signup';
  static const String loginSubtitle =
      'Login & sign up for free to access any of our products';
  static const String welcomeToTandem = 'Welcome to Tandem';
  static const String chooseSignInMethod = 'Choose how you’d like to sign in.';
  static const String continueWithGoogle = 'Continue With Google';
  static const String createCompanyAccount = ' Company Account';
  static const String companyAccountLabel = 'Company Account';
  static const String engineerLogin = 'Engineer Login';
  static const String clientLogin = 'Client Login';
  static const String clientLoginDescription =
      'Access your projects, documents and reports.';
  static const String engineerLoginDescription =
      'Review shared reports and manage your assigned clients.';
  static const String clientLoginIdLabel = 'Client Login ID';
  static const String engineerLoginIdLabel = 'Engineer Login ID';
  static const String signInToWorkspace = 'Sign in to Workspace';
  static const String signInToEngineerWorkspace =
      'Sign in to Engineer Workspace';
  static const String backToSignInOptions = 'Back to sign-in options';
  static const String orClientAccess = 'Or Client Access';
  static const String orLoginIdAccess = 'Or sign in with your Login ID';
  static const String loginIdLabel = 'Login ID';
  static const String loginIdPlaceholder = 'Enter your login ID';
  static const String loginIdHelper =
      'Use the login ID provided by your administrator.';
  static const String userIdWorkEmail = 'User ID / Work Email';
  static const String password = 'Password';
  static const String confirmPassword = 'Confirm Password';
  static const String continueLabel = 'Continue';
  static const String companyLegalName = 'Company Legal Name';
  static const String companyRegistrationOptional =
      'Company Registration / Contractor ID (Optional)';
  static const String alreadyHaveAccount = 'Already have an account? Sign in';
  static const String logOut = 'Log out';

  // Workspace
  static const String newDocument = 'New Document';
  static const String sharedReports = 'Shared Reports';
  static const String projects = 'Projects';
  static const String productOverview = 'Product Overview';
  static const String createNewDocumentReview = 'Create New Document Review';
  static const String projectName = 'Project Name';
  static const String liftCategoryOptional =
      'Lift Category / Operation Type (Optional)';
  static const String createProject = 'Create Project';
  static const String cancel = 'Cancel';

  // Analysis Wizard
  static const String selectSourceDocument = 'Select Source Document';
  static const String selectDocument = 'Select Document';
  static const String analyzeDocument = 'Analyze Document';
  static const String selectLiftPlan = 'Select lift plan';
  static const String readingPdf = 'Reading PDF...';
  static const String browse = 'Browse';
  static const String replace = 'Replace';
  static const String analyze = 'Analyze';
  static const String yourDocumentsAreReady = 'Your documents are ready';
  static const String generatingYourAuditReport =
      'Generating your audit report';
  static const String analyzingBothPdfs =
      'Analyzing both PDFs. Please keep this page open.';
  static const String checkRequirementsAndReview =
      'Check requirements, inspect deviations, and review findings.';
  static const String selectYourDocuments = 'Select your documents';
  static const String browseAndSelectBothPdfs =
      'Browse and select both PDF files to enable analysis.';
  static const String maxFileSizeNote = 'PDF only • Maximum 25 MB per file';

  // Report & Discussion
  static const String share = 'Share';
  static const String downloadReport = 'Download Report';
  static const String shareToAssignedEngineer = 'Share to assigned engineer';
  static const String send = 'Send';
  static const String filesReviewed = 'Files reviewed';
  static const String summary = 'Summary';
  static const String findings = 'Findings';
  static const String suggestedNextSteps = 'Suggested next steps';
  static const String scopeAndNotes = 'Scope and notes';
  static const String engineerConsultationTitle =
      'Engineer Consultation & Live Discussion';
  static const String askQuestionHint =
      'Ask a question about this report or message engineer...';
}
