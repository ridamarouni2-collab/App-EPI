import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('fr'),
  ];

  /// No description provided for @appName.
  ///
  /// In fr, this message translates to:
  /// **'UNDERGROUND SCAN AI'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In fr, this message translates to:
  /// **'Investigation des réseaux enterrés & gestion HSE'**
  String get appTagline;

  /// No description provided for @splashLoading.
  ///
  /// In fr, this message translates to:
  /// **'Initialisation…'**
  String get splashLoading;

  /// No description provided for @loginTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Accédez à votre espace d\'inspection'**
  String get loginSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get passwordLabel;

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signIn;

  /// No description provided for @forgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get forgotPassword;

  /// No description provided for @showPassword.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le mot de passe'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le mot de passe'**
  String get hidePassword;

  /// No description provided for @emailRequired.
  ///
  /// In fr, this message translates to:
  /// **'L\'adresse e-mail est obligatoire'**
  String get emailRequired;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail invalide'**
  String get emailInvalid;

  /// No description provided for @passwordRequired.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe est obligatoire'**
  String get passwordRequired;

  /// No description provided for @passwordTooShort.
  ///
  /// In fr, this message translates to:
  /// **'Au moins {count} caractères'**
  String passwordTooShort(int count);

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In fr, this message translates to:
  /// **'E-mail ou mot de passe incorrect'**
  String get errorInvalidCredentials;

  /// No description provided for @errorUnavailableInDemo.
  ///
  /// In fr, this message translates to:
  /// **'Fonction indisponible en mode démonstration : elle nécessite Firebase (phase 2).'**
  String get errorUnavailableInDemo;

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Erreur réseau. Vérifiez votre connexion.'**
  String get errorNetwork;

  /// No description provided for @errorUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur inattendue s\'est produite.'**
  String get errorUnknown;

  /// No description provided for @demoModeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mode démonstration local'**
  String get demoModeTitle;

  /// No description provided for @demoModeBody.
  ///
  /// In fr, this message translates to:
  /// **'Firebase n\'est pas encore configuré (phase 2). La connexion utilise des comptes de démonstration stockés localement. Mot de passe commun : {password}'**
  String demoModeBody(String password);

  /// No description provided for @demoAccountsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Comptes de démonstration'**
  String get demoAccountsTitle;

  /// No description provided for @useThisAccount.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser ce compte'**
  String get useThisAccount;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser le mot de passe'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordBody.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre adresse e-mail. Un lien de réinitialisation vous sera envoyé.'**
  String get forgotPasswordBody;

  /// No description provided for @sendResetLink.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le lien'**
  String get sendResetLink;

  /// No description provided for @resetLinkSent.
  ///
  /// In fr, this message translates to:
  /// **'Si un compte existe pour {email}, un lien de réinitialisation a été envoyé.'**
  String resetLinkSent(String email);

  /// No description provided for @backToLogin.
  ///
  /// In fr, this message translates to:
  /// **'Retour à la connexion'**
  String get backToLogin;

  /// No description provided for @roleAdministrator.
  ///
  /// In fr, this message translates to:
  /// **'Administrateur'**
  String get roleAdministrator;

  /// No description provided for @roleMaintenance.
  ///
  /// In fr, this message translates to:
  /// **'Maintenance'**
  String get roleMaintenance;

  /// No description provided for @roleHse.
  ///
  /// In fr, this message translates to:
  /// **'HSE'**
  String get roleHse;

  /// No description provided for @roleInspector.
  ///
  /// In fr, this message translates to:
  /// **'Inspecteur'**
  String get roleInspector;

  /// No description provided for @dashboardTitle.
  ///
  /// In fr, this message translates to:
  /// **'Tableau de bord'**
  String get dashboardTitle;

  /// No description provided for @greeting.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour, {name}'**
  String greeting(String name);

  /// No description provided for @dashboardSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Synthèse des inspections de réseaux enterrés'**
  String get dashboardSubtitle;

  /// No description provided for @hseWarning.
  ///
  /// In fr, this message translates to:
  /// **'AVERTISSEMENT : Réseau enterré possible. Ne pas percer avant vérification et autorisation.'**
  String get hseWarning;

  /// No description provided for @demoDataBanner.
  ///
  /// In fr, this message translates to:
  /// **'Données de démonstration affichées : elles ne correspondent à aucune inspection réelle.'**
  String get demoDataBanner;

  /// No description provided for @demoBadge.
  ///
  /// In fr, this message translates to:
  /// **'DÉMO'**
  String get demoBadge;

  /// No description provided for @keyIndicators.
  ///
  /// In fr, this message translates to:
  /// **'Indicateurs clés'**
  String get keyIndicators;

  /// No description provided for @statInspections.
  ///
  /// In fr, this message translates to:
  /// **'Inspections'**
  String get statInspections;

  /// No description provided for @statScanSessions.
  ///
  /// In fr, this message translates to:
  /// **'Sessions de scan'**
  String get statScanSessions;

  /// No description provided for @statSuspectedLocations.
  ///
  /// In fr, this message translates to:
  /// **'Emplacements suspectés'**
  String get statSuspectedLocations;

  /// No description provided for @statSuspectedHint.
  ///
  /// In fr, this message translates to:
  /// **'Hypothèses non confirmées'**
  String get statSuspectedHint;

  /// No description provided for @statVerifiedNetworks.
  ///
  /// In fr, this message translates to:
  /// **'Réseaux vérifiés'**
  String get statVerifiedNetworks;

  /// No description provided for @statVerifiedHint.
  ///
  /// In fr, this message translates to:
  /// **'Vérification physique'**
  String get statVerifiedHint;

  /// No description provided for @statOpenRiskZones.
  ///
  /// In fr, this message translates to:
  /// **'Zones à risque ouvertes'**
  String get statOpenRiskZones;

  /// No description provided for @evidenceLevels.
  ///
  /// In fr, this message translates to:
  /// **'Niveaux de preuve'**
  String get evidenceLevels;

  /// No description provided for @evidenceLevelsHint.
  ///
  /// In fr, this message translates to:
  /// **'Un smartphone ne voit pas à travers le béton. Chaque information est classée selon sa source.'**
  String get evidenceLevelsHint;

  /// No description provided for @statusSuspected.
  ///
  /// In fr, this message translates to:
  /// **'Suspecté'**
  String get statusSuspected;

  /// No description provided for @statusDocumented.
  ///
  /// In fr, this message translates to:
  /// **'Documenté'**
  String get statusDocumented;

  /// No description provided for @statusPhysicallyVerified.
  ///
  /// In fr, this message translates to:
  /// **'Vérifié physiquement'**
  String get statusPhysicallyVerified;

  /// No description provided for @statusRejected.
  ///
  /// In fr, this message translates to:
  /// **'Rejeté'**
  String get statusRejected;

  /// No description provided for @modules.
  ///
  /// In fr, this message translates to:
  /// **'Modules'**
  String get modules;

  /// No description provided for @moduleScanner.
  ///
  /// In fr, this message translates to:
  /// **'Scanner'**
  String get moduleScanner;

  /// No description provided for @moduleAiAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA'**
  String get moduleAiAnalysis;

  /// No description provided for @moduleNetworkMap.
  ///
  /// In fr, this message translates to:
  /// **'Carte réseau'**
  String get moduleNetworkMap;

  /// No description provided for @moduleAr.
  ///
  /// In fr, this message translates to:
  /// **'Réalité augmentée'**
  String get moduleAr;

  /// No description provided for @moduleHse.
  ///
  /// In fr, this message translates to:
  /// **'Risques HSE'**
  String get moduleHse;

  /// No description provided for @moduleHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get moduleHistory;

  /// No description provided for @moduleReports.
  ///
  /// In fr, this message translates to:
  /// **'Rapports PDF'**
  String get moduleReports;

  /// No description provided for @availableInPhase.
  ///
  /// In fr, this message translates to:
  /// **'Phase {phase}'**
  String availableInPhase(int phase);

  /// No description provided for @moduleNotYetAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Module prévu en phase {phase} — pas encore disponible'**
  String moduleNotYetAvailable(int phase);

  /// No description provided for @recentActivities.
  ///
  /// In fr, this message translates to:
  /// **'Activités récentes'**
  String get recentActivities;

  /// No description provided for @noActivities.
  ///
  /// In fr, this message translates to:
  /// **'Aucune activité enregistrée'**
  String get noActivities;

  /// No description provided for @noActivitiesHint.
  ///
  /// In fr, this message translates to:
  /// **'Les inspections et sessions de scan apparaîtront ici.'**
  String get noActivitiesHint;

  /// No description provided for @activityInspection.
  ///
  /// In fr, this message translates to:
  /// **'Inspection'**
  String get activityInspection;

  /// No description provided for @activityScanSession.
  ///
  /// In fr, this message translates to:
  /// **'Session de scan'**
  String get activityScanSession;

  /// No description provided for @activityRiskZone.
  ///
  /// In fr, this message translates to:
  /// **'Zone à risque'**
  String get activityRiskZone;

  /// No description provided for @activityNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Réseau'**
  String get activityNetwork;

  /// No description provided for @activityReport.
  ///
  /// In fr, this message translates to:
  /// **'Rapport'**
  String get activityReport;

  /// No description provided for @loadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger les données.'**
  String get loadError;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settingsTitle;

  /// No description provided for @account.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get account;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @languageFrench.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @languageArabic.
  ///
  /// In fr, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @theme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeDark;

  /// No description provided for @demoData.
  ///
  /// In fr, this message translates to:
  /// **'Données de démonstration'**
  String get demoData;

  /// No description provided for @demoDataDescription.
  ///
  /// In fr, this message translates to:
  /// **'Afficher un jeu de données fictif, clairement marqué DÉMO, pour présenter l\'application.'**
  String get demoDataDescription;

  /// No description provided for @about.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get about;

  /// No description provided for @version.
  ///
  /// In fr, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @signOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get signOut;

  /// No description provided for @signOutConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Voulez-vous vraiment vous déconnecter ?'**
  String get signOutConfirm;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @errorAccountNotActivated.
  ///
  /// In fr, this message translates to:
  /// **'Compte en attente d\'activation : un administrateur doit vous attribuer un rôle.'**
  String get errorAccountNotActivated;

  /// No description provided for @errorAccountDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Ce compte a été désactivé. Contactez un administrateur.'**
  String get errorAccountDisabled;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In fr, this message translates to:
  /// **'Trop de tentatives. Réessayez dans quelques minutes.'**
  String get errorTooManyRequests;

  /// No description provided for @backend.
  ///
  /// In fr, this message translates to:
  /// **'Serveur de données'**
  String get backend;

  /// No description provided for @backendFirebase.
  ///
  /// In fr, this message translates to:
  /// **'Firebase — projet {projectId}'**
  String backendFirebase(String projectId);

  /// No description provided for @backendFirebaseEmulator.
  ///
  /// In fr, this message translates to:
  /// **'Émulateur Firebase local — projet {projectId}'**
  String backendFirebaseEmulator(String projectId);

  /// No description provided for @backendDemo.
  ///
  /// In fr, this message translates to:
  /// **'Mode démonstration local (aucune donnée envoyée)'**
  String get backendDemo;

  /// No description provided for @administration.
  ///
  /// In fr, this message translates to:
  /// **'Administration'**
  String get administration;

  /// No description provided for @manageUsers.
  ///
  /// In fr, this message translates to:
  /// **'Gestion des utilisateurs'**
  String get manageUsers;

  /// No description provided for @manageUsersSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Rôles et accès des comptes'**
  String get manageUsersSubtitle;

  /// No description provided for @usersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs'**
  String get usersTitle;

  /// No description provided for @userAdminDemoNotice.
  ///
  /// In fr, this message translates to:
  /// **'Mode démonstration : la liste des comptes de démonstration est en lecture seule. La gestion des rôles nécessite Firebase.'**
  String get userAdminDemoNotice;

  /// No description provided for @roleNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun rôle (en attente)'**
  String get roleNone;

  /// No description provided for @roleLabel.
  ///
  /// In fr, this message translates to:
  /// **'Rôle'**
  String get roleLabel;

  /// No description provided for @accountActive.
  ///
  /// In fr, this message translates to:
  /// **'Compte actif'**
  String get accountActive;

  /// No description provided for @accountInactive.
  ///
  /// In fr, this message translates to:
  /// **'Compte désactivé'**
  String get accountInactive;

  /// No description provided for @you.
  ///
  /// In fr, this message translates to:
  /// **'vous'**
  String get you;

  /// No description provided for @roleUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Rôle mis à jour. Il s\'appliquera à la prochaine connexion de l\'utilisateur.'**
  String get roleUpdated;

  /// No description provided for @accountStatusUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Statut du compte mis à jour.'**
  String get accountStatusUpdated;

  /// No description provided for @noUsers.
  ///
  /// In fr, this message translates to:
  /// **'Aucun utilisateur'**
  String get noUsers;

  /// No description provided for @userAdminPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Action refusée : réservée aux administrateurs.'**
  String get userAdminPermissionDenied;

  /// No description provided for @userAdminInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Requête invalide.'**
  String get userAdminInvalid;

  /// No description provided for @userAdminSelfLockout.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas retirer vos propres droits d\'administrateur ni désactiver votre compte.'**
  String get userAdminSelfLockout;

  /// No description provided for @sitesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Sites'**
  String get sitesTitle;

  /// No description provided for @selectSite.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un site'**
  String get selectSite;

  /// No description provided for @noSiteSelected.
  ///
  /// In fr, this message translates to:
  /// **'Aucun site sélectionné'**
  String get noSiteSelected;

  /// No description provided for @activeSite.
  ///
  /// In fr, this message translates to:
  /// **'Site actif'**
  String get activeSite;

  /// No description provided for @newSite.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau site'**
  String get newSite;

  /// No description provided for @siteName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du site'**
  String get siteName;

  /// No description provided for @companyName.
  ///
  /// In fr, this message translates to:
  /// **'Entreprise'**
  String get companyName;

  /// No description provided for @siteAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get siteAddress;

  /// No description provided for @siteLocalOrigin.
  ///
  /// In fr, this message translates to:
  /// **'Origine des coordonnées locales'**
  String get siteLocalOrigin;

  /// No description provided for @siteLocalOriginHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : angle NE du poteau C4, niveau du sol'**
  String get siteLocalOriginHint;

  /// No description provided for @recordGpsPosition.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer ma position GPS'**
  String get recordGpsPosition;

  /// No description provided for @gpsRecorded.
  ///
  /// In fr, this message translates to:
  /// **'Position GPS enregistrée (±{meters} m)'**
  String gpsRecorded(String meters);

  /// No description provided for @create.
  ///
  /// In fr, this message translates to:
  /// **'Créer'**
  String get create;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @fieldRequired.
  ///
  /// In fr, this message translates to:
  /// **'Champ obligatoire'**
  String get fieldRequired;

  /// No description provided for @noSites.
  ///
  /// In fr, this message translates to:
  /// **'Aucun site'**
  String get noSites;

  /// No description provided for @noSitesAdminHint.
  ///
  /// In fr, this message translates to:
  /// **'Créez le premier site de l\'usine.'**
  String get noSitesAdminHint;

  /// No description provided for @noSitesUserHint.
  ///
  /// In fr, this message translates to:
  /// **'Aucun site n\'existe encore. Un administrateur doit en créer un.'**
  String get noSitesUserHint;

  /// No description provided for @siteCreated.
  ///
  /// In fr, this message translates to:
  /// **'Site créé'**
  String get siteCreated;

  /// No description provided for @demoSiteNotice.
  ///
  /// In fr, this message translates to:
  /// **'Site de démonstration : les données restent en mémoire et disparaissent à la fermeture de l\'application.'**
  String get demoSiteNotice;

  /// No description provided for @gpsUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'GPS indisponible'**
  String get gpsUnavailable;

  /// No description provided for @gpsServiceDisabled.
  ///
  /// In fr, this message translates to:
  /// **'Localisation désactivée sur l\'appareil'**
  String get gpsServiceDisabled;

  /// No description provided for @gpsPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Autorisation de localisation refusée'**
  String get gpsPermissionDenied;

  /// No description provided for @gpsPermissionDeniedForever.
  ///
  /// In fr, this message translates to:
  /// **'Localisation refusée (à autoriser dans les réglages)'**
  String get gpsPermissionDeniedForever;

  /// No description provided for @gpsTimeout.
  ///
  /// In fr, this message translates to:
  /// **'Aucune position GPS obtenue (fréquent en intérieur)'**
  String get gpsTimeout;

  /// No description provided for @gpsAccuracy.
  ///
  /// In fr, this message translates to:
  /// **'±{meters} m'**
  String gpsAccuracy(String meters);

  /// No description provided for @newScanSession.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle session de scan'**
  String get newScanSession;

  /// No description provided for @areaDescription.
  ///
  /// In fr, this message translates to:
  /// **'Zone inspectée'**
  String get areaDescription;

  /// No description provided for @areaDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Entrepôt B, travée 3'**
  String get areaDescriptionHint;

  /// No description provided for @notesLabel.
  ///
  /// In fr, this message translates to:
  /// **'Notes'**
  String get notesLabel;

  /// No description provided for @startSession.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer la session'**
  String get startSession;

  /// No description provided for @sessionStartedNoGps.
  ///
  /// In fr, this message translates to:
  /// **'Session créée sans position : {reason}'**
  String sessionStartedNoGps(String reason);

  /// No description provided for @capturePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get capturePhoto;

  /// No description provided for @startVideo.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer la vidéo'**
  String get startVideo;

  /// No description provided for @stopVideo.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter la vidéo'**
  String get stopVideo;

  /// No description provided for @flash.
  ///
  /// In fr, this message translates to:
  /// **'Flash'**
  String get flash;

  /// No description provided for @flashOff.
  ///
  /// In fr, this message translates to:
  /// **'Flash désactivé'**
  String get flashOff;

  /// No description provided for @flashAuto.
  ///
  /// In fr, this message translates to:
  /// **'Flash automatique'**
  String get flashAuto;

  /// No description provided for @flashOn.
  ///
  /// In fr, this message translates to:
  /// **'Flash activé'**
  String get flashOn;

  /// No description provided for @torch.
  ///
  /// In fr, this message translates to:
  /// **'Lampe torche'**
  String get torch;

  /// No description provided for @cameraUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Aucune caméra disponible sur cet appareil.'**
  String get cameraUnavailable;

  /// No description provided for @cameraPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Accès à la caméra refusé. Autorisez-le dans les réglages.'**
  String get cameraPermissionDenied;

  /// No description provided for @cameraError.
  ///
  /// In fr, this message translates to:
  /// **'Erreur caméra : {code}'**
  String cameraError(String code);

  /// No description provided for @importFromGallery.
  ///
  /// In fr, this message translates to:
  /// **'Importer depuis la galerie'**
  String get importFromGallery;

  /// No description provided for @uploading.
  ///
  /// In fr, this message translates to:
  /// **'Envoi…'**
  String get uploading;

  /// No description provided for @uploadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échec de l\'envoi'**
  String get uploadFailed;

  /// No description provided for @savedMediaCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun média enregistré} =1{1 média enregistré} other{{count} médias enregistrés}}'**
  String savedMediaCount(int count);

  /// No description provided for @finish.
  ///
  /// In fr, this message translates to:
  /// **'Terminer'**
  String get finish;

  /// No description provided for @videoLimit.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo limitée à {seconds} s'**
  String videoLimit(int seconds);

  /// No description provided for @cameraNotice.
  ///
  /// In fr, this message translates to:
  /// **'La caméra documente la surface visible. Elle ne détecte pas les canalisations sous le béton.'**
  String get cameraNotice;

  /// No description provided for @errorFileTooLarge.
  ///
  /// In fr, this message translates to:
  /// **'Fichier trop volumineux'**
  String get errorFileTooLarge;

  /// No description provided for @errorUnsupportedType.
  ///
  /// In fr, this message translates to:
  /// **'Type de fichier non pris en charge'**
  String get errorUnsupportedType;

  /// No description provided for @errorEmptyFile.
  ///
  /// In fr, this message translates to:
  /// **'Fichier vide'**
  String get errorEmptyFile;

  /// No description provided for @sessionOpen.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get sessionOpen;

  /// No description provided for @sessionClosed.
  ///
  /// In fr, this message translates to:
  /// **'Clôturée'**
  String get sessionClosed;

  /// No description provided for @closeSession.
  ///
  /// In fr, this message translates to:
  /// **'Clôturer la session'**
  String get closeSession;

  /// No description provided for @closeSessionConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Clôturer cette session ? Aucun média ne pourra plus y être ajouté.'**
  String get closeSessionConfirm;

  /// No description provided for @resumeCapture.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre la capture'**
  String get resumeCapture;

  /// No description provided for @startedAt.
  ///
  /// In fr, this message translates to:
  /// **'Début'**
  String get startedAt;

  /// No description provided for @endedAt.
  ///
  /// In fr, this message translates to:
  /// **'Fin'**
  String get endedAt;

  /// No description provided for @inspector.
  ///
  /// In fr, this message translates to:
  /// **'Inspecteur'**
  String get inspector;

  /// No description provided for @positionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Position'**
  String get positionLabel;

  /// No description provided for @notAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Non disponible'**
  String get notAvailable;

  /// No description provided for @mediaTitle.
  ///
  /// In fr, this message translates to:
  /// **'Médias'**
  String get mediaTitle;

  /// No description provided for @noMedia.
  ///
  /// In fr, this message translates to:
  /// **'Aucun média'**
  String get noMedia;

  /// No description provided for @sourceGallery.
  ///
  /// In fr, this message translates to:
  /// **'Importé (galerie)'**
  String get sourceGallery;

  /// No description provided for @sourceCamera.
  ///
  /// In fr, this message translates to:
  /// **'Caméra de l\'application'**
  String get sourceCamera;

  /// No description provided for @sha256Label.
  ///
  /// In fr, this message translates to:
  /// **'Empreinte SHA-256'**
  String get sha256Label;

  /// No description provided for @sizeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Taille'**
  String get sizeLabel;

  /// No description provided for @capturedAt.
  ///
  /// In fr, this message translates to:
  /// **'Capturé le'**
  String get capturedAt;

  /// No description provided for @importedAt.
  ///
  /// In fr, this message translates to:
  /// **'Importé le'**
  String get importedAt;

  /// No description provided for @annotate.
  ///
  /// In fr, this message translates to:
  /// **'Annoter'**
  String get annotate;

  /// No description provided for @annotationCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucune annotation} =1{1 annotation} other{{count} annotations}}'**
  String annotationCount(int count);

  /// No description provided for @videoPlaybackUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Lecture vidéo indisponible ici (démonstration sur navigateur).'**
  String get videoPlaybackUnavailable;

  /// No description provided for @showAnnotations.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les annotations'**
  String get showAnnotations;

  /// No description provided for @annotationTitle.
  ///
  /// In fr, this message translates to:
  /// **'Annotation'**
  String get annotationTitle;

  /// No description provided for @toolFreehand.
  ///
  /// In fr, this message translates to:
  /// **'Main levée'**
  String get toolFreehand;

  /// No description provided for @toolArrow.
  ///
  /// In fr, this message translates to:
  /// **'Flèche'**
  String get toolArrow;

  /// No description provided for @toolCircle.
  ///
  /// In fr, this message translates to:
  /// **'Cercle'**
  String get toolCircle;

  /// No description provided for @toolLabel.
  ///
  /// In fr, this message translates to:
  /// **'Texte'**
  String get toolLabel;

  /// No description provided for @undo.
  ///
  /// In fr, this message translates to:
  /// **'Annuler la dernière'**
  String get undo;

  /// No description provided for @clearAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout effacer'**
  String get clearAll;

  /// No description provided for @labelText.
  ///
  /// In fr, this message translates to:
  /// **'Texte de l\'étiquette'**
  String get labelText;

  /// No description provided for @annotationNotice.
  ///
  /// In fr, this message translates to:
  /// **'Les annotations sont enregistrées à part : la photo originale n\'est jamais modifiée.'**
  String get annotationNotice;

  /// No description provided for @annotationsSaved.
  ///
  /// In fr, this message translates to:
  /// **'Annotations enregistrées'**
  String get annotationsSaved;

  /// No description provided for @color.
  ///
  /// In fr, this message translates to:
  /// **'Couleur'**
  String get color;

  /// No description provided for @discardChangesQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Abandonner les modifications non enregistrées ?'**
  String get discardChangesQuestion;

  /// No description provided for @discard.
  ///
  /// In fr, this message translates to:
  /// **'Abandonner'**
  String get discard;

  /// No description provided for @ok.
  ///
  /// In fr, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @historyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique des scans'**
  String get historyTitle;

  /// No description provided for @searchHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher (référence, zone, notes, inspecteur)'**
  String get searchHint;

  /// No description provided for @filterAll.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get filterAll;

  /// No description provided for @filterMine.
  ///
  /// In fr, this message translates to:
  /// **'Mes sessions'**
  String get filterMine;

  /// No description provided for @period7.
  ///
  /// In fr, this message translates to:
  /// **'7 jours'**
  String get period7;

  /// No description provided for @period30.
  ///
  /// In fr, this message translates to:
  /// **'30 jours'**
  String get period30;

  /// No description provided for @periodAll.
  ///
  /// In fr, this message translates to:
  /// **'Toute période'**
  String get periodAll;

  /// No description provided for @noSessions.
  ///
  /// In fr, this message translates to:
  /// **'Aucune session'**
  String get noSessions;

  /// No description provided for @noSessionsHint.
  ///
  /// In fr, this message translates to:
  /// **'Les sessions de scan de ce site apparaîtront ici.'**
  String get noSessionsHint;

  /// No description provided for @noSessionsMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucune session ne correspond aux filtres.'**
  String get noSessionsMatch;

  /// No description provided for @mediaCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun média} =1{1 média} other{{count} médias}}'**
  String mediaCount(int count);

  /// No description provided for @errorConcurrent.
  ///
  /// In fr, this message translates to:
  /// **'Cet élément a été modifié entre-temps. Les données ont été rechargées, réessayez.'**
  String get errorConcurrent;

  /// No description provided for @errorPermission.
  ///
  /// In fr, this message translates to:
  /// **'Action non autorisée pour votre rôle.'**
  String get errorPermission;

  /// No description provided for @errorValidation.
  ///
  /// In fr, this message translates to:
  /// **'Données invalides : {details}'**
  String errorValidation(String details);

  /// No description provided for @sessionNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Session introuvable'**
  String get sessionNotFound;

  /// No description provided for @selectSiteFirst.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez d\'abord un site.'**
  String get selectSiteFirst;

  /// No description provided for @manageSites.
  ///
  /// In fr, this message translates to:
  /// **'Gérer les sites'**
  String get manageSites;

  /// No description provided for @sourceLabel.
  ///
  /// In fr, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @filterClosed.
  ///
  /// In fr, this message translates to:
  /// **'Clôturées'**
  String get filterClosed;

  /// No description provided for @filterOpen.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get filterOpen;

  /// No description provided for @indicatorInspectionCover.
  ///
  /// In fr, this message translates to:
  /// **'Tampon / regard circulaire'**
  String get indicatorInspectionCover;

  /// No description provided for @indicatorManhole.
  ///
  /// In fr, this message translates to:
  /// **'Regard de visite'**
  String get indicatorManhole;

  /// No description provided for @indicatorConcreteRepair.
  ///
  /// In fr, this message translates to:
  /// **'Reprise de béton'**
  String get indicatorConcreteRepair;

  /// No description provided for @indicatorSurfaceCrack.
  ///
  /// In fr, this message translates to:
  /// **'Fissure ou joint'**
  String get indicatorSurfaceCrack;

  /// No description provided for @indicatorWaterStain.
  ///
  /// In fr, this message translates to:
  /// **'Trace d\'humidité possible'**
  String get indicatorWaterStain;

  /// No description provided for @indicatorPipeAccessPoint.
  ///
  /// In fr, this message translates to:
  /// **'Point d\'accès visible à une canalisation'**
  String get indicatorPipeAccessPoint;

  /// No description provided for @indicatorSurfaceMarking.
  ///
  /// In fr, this message translates to:
  /// **'Marquage au sol'**
  String get indicatorSurfaceMarking;

  /// No description provided for @descInspectionCover.
  ///
  /// In fr, this message translates to:
  /// **'Contour circulaire détecté : possible tampon ou regard rond.'**
  String get descInspectionCover;

  /// No description provided for @descManhole.
  ///
  /// In fr, this message translates to:
  /// **'Regard de visite visible en surface.'**
  String get descManhole;

  /// No description provided for @descConcreteRepair.
  ///
  /// In fr, this message translates to:
  /// **'Zone de béton repris (texture ou teinte différente).'**
  String get descConcreteRepair;

  /// No description provided for @descSurfaceCrack.
  ///
  /// In fr, this message translates to:
  /// **'Ligne sombre et fine : fissure ou joint possible.'**
  String get descSurfaceCrack;

  /// No description provided for @descWaterStain.
  ///
  /// In fr, this message translates to:
  /// **'Zone sombre diffuse : possible trace d\'humidité.'**
  String get descWaterStain;

  /// No description provided for @descPipeAccessPoint.
  ///
  /// In fr, this message translates to:
  /// **'Accès visible à une conduite (bouche, regard ouvert, sortie).'**
  String get descPipeAccessPoint;

  /// No description provided for @descSurfaceMarking.
  ///
  /// In fr, this message translates to:
  /// **'Marquage peint au sol ({colour}).'**
  String descSurfaceMarking(String colour);

  /// No description provided for @actionCover.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier sur les plans ; ouvrir uniquement avec autorisation et inspecter à la caméra pour identifier la canalisation et sa profondeur.'**
  String get actionCover;

  /// No description provided for @actionConcreteRepair.
  ///
  /// In fr, this message translates to:
  /// **'Consulter l\'historique des travaux : une reprise linéaire peut correspondre à une ancienne tranchée de canalisation.'**
  String get actionConcreteRepair;

  /// No description provided for @actionCrack.
  ///
  /// In fr, this message translates to:
  /// **'Mesurer et suivre la fissure, contrôler l\'humidité. Ne pas percer à proximité sans vérification.'**
  String get actionCrack;

  /// No description provided for @actionWaterStain.
  ///
  /// In fr, this message translates to:
  /// **'Mesurer l\'humidité (humidimètre), rechercher une fuite et comparer avec les plans du réseau.'**
  String get actionWaterStain;

  /// No description provided for @actionAccessPoint.
  ///
  /// In fr, this message translates to:
  /// **'Identifier la conduite (matériau, diamètre) et reporter sa position sur la carte réseau.'**
  String get actionAccessPoint;

  /// No description provided for @actionMarking.
  ///
  /// In fr, this message translates to:
  /// **'Identifier la signification du marquage auprès de la maintenance ou sur les plans.'**
  String get actionMarking;

  /// No description provided for @colourRed.
  ///
  /// In fr, this message translates to:
  /// **'rouge'**
  String get colourRed;

  /// No description provided for @colourOrange.
  ///
  /// In fr, this message translates to:
  /// **'orange'**
  String get colourOrange;

  /// No description provided for @colourYellow.
  ///
  /// In fr, this message translates to:
  /// **'jaune'**
  String get colourYellow;

  /// No description provided for @colourGreen.
  ///
  /// In fr, this message translates to:
  /// **'vert'**
  String get colourGreen;

  /// No description provided for @colourBlue.
  ///
  /// In fr, this message translates to:
  /// **'bleu'**
  String get colourBlue;

  /// No description provided for @colourPurple.
  ///
  /// In fr, this message translates to:
  /// **'violet'**
  String get colourPurple;

  /// No description provided for @aiAnalysisTitle.
  ///
  /// In fr, this message translates to:
  /// **'Analyse IA'**
  String get aiAnalysisTitle;

  /// No description provided for @analyzeImage.
  ///
  /// In fr, this message translates to:
  /// **'Analyser'**
  String get analyzeImage;

  /// No description provided for @aiDisclaimer.
  ///
  /// In fr, this message translates to:
  /// **'Hypothèses générées à partir d\'indices visibles en surface. Elles ne confirment pas la présence, le tracé ni la profondeur d\'une canalisation.'**
  String get aiDisclaimer;

  /// No description provided for @analyzerHeuristic.
  ///
  /// In fr, this message translates to:
  /// **'Analyse d\'image sur l\'appareil · {id} {version} · scores heuristiques non calibrés'**
  String analyzerHeuristic(String id, String version);

  /// No description provided for @runAnalysis.
  ///
  /// In fr, this message translates to:
  /// **'Lancer l\'analyse'**
  String get runAnalysis;

  /// No description provided for @analyzing.
  ///
  /// In fr, this message translates to:
  /// **'Analyse en cours…'**
  String get analyzing;

  /// No description provided for @noDetection.
  ///
  /// In fr, this message translates to:
  /// **'Aucun indice détecté automatiquement. Cela ne signifie pas l\'absence de réseau.'**
  String get noDetection;

  /// No description provided for @saveHypotheses.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucune hypothèse sélectionnée} =1{Enregistrer 1 hypothèse} other{Enregistrer {count} hypothèses}}'**
  String saveHypotheses(int count);

  /// No description provided for @hypothesesSaved.
  ///
  /// In fr, this message translates to:
  /// **'Hypothèses enregistrées (statut : suspecté)'**
  String get hypothesesSaved;

  /// No description provided for @alreadyAnalyzed.
  ///
  /// In fr, this message translates to:
  /// **'Cette photo a déjà été analysée avec {id} {version}.'**
  String alreadyAnalyzed(String id, String version);

  /// No description provided for @analysisUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Format d\'image non pris en charge par l\'analyse (ex. HEIC).'**
  String get analysisUnsupported;

  /// No description provided for @analysisTooSmall.
  ///
  /// In fr, this message translates to:
  /// **'Image trop petite pour être analysée.'**
  String get analysisTooSmall;

  /// No description provided for @addManualObservation.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une observation manuelle'**
  String get addManualObservation;

  /// No description provided for @drawBoxHint.
  ///
  /// In fr, this message translates to:
  /// **'Tracez un rectangle autour de l\'indice visible.'**
  String get drawBoxHint;

  /// No description provided for @indicatorLabel.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'indice'**
  String get indicatorLabel;

  /// No description provided for @commentLabel.
  ///
  /// In fr, this message translates to:
  /// **'Commentaire'**
  String get commentLabel;

  /// No description provided for @manualObservation.
  ///
  /// In fr, this message translates to:
  /// **'Observation manuelle'**
  String get manualObservation;

  /// No description provided for @observationSaved.
  ///
  /// In fr, this message translates to:
  /// **'Observation enregistrée'**
  String get observationSaved;

  /// No description provided for @scoreLabel.
  ///
  /// In fr, this message translates to:
  /// **'Score {percent} %'**
  String scoreLabel(int percent);

  /// No description provided for @recommendedAction.
  ///
  /// In fr, this message translates to:
  /// **'Action recommandée'**
  String get recommendedAction;

  /// No description provided for @savedObservations.
  ///
  /// In fr, this message translates to:
  /// **'Observations enregistrées'**
  String get savedObservations;

  /// No description provided for @candidates.
  ///
  /// In fr, this message translates to:
  /// **'Résultats de l\'analyse (non enregistrés)'**
  String get candidates;

  /// No description provided for @reviewPending.
  ///
  /// In fr, this message translates to:
  /// **'À examiner'**
  String get reviewPending;

  /// No description provided for @reviewConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Indice visuel confirmé'**
  String get reviewConfirmed;

  /// No description provided for @reviewDismissed.
  ///
  /// In fr, this message translates to:
  /// **'Écarté'**
  String get reviewDismissed;

  /// No description provided for @confirmVisual.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer l\'indice'**
  String get confirmVisual;

  /// No description provided for @dismiss.
  ///
  /// In fr, this message translates to:
  /// **'Écarter'**
  String get dismiss;

  /// No description provided for @confirmVisualNote.
  ///
  /// In fr, this message translates to:
  /// **'Confirme l\'indice visible uniquement, pas la canalisation.'**
  String get confirmVisualNote;

  /// No description provided for @allIndicators.
  ///
  /// In fr, this message translates to:
  /// **'Tous les indices'**
  String get allIndicators;

  /// No description provided for @noObservations.
  ///
  /// In fr, this message translates to:
  /// **'Aucune observation'**
  String get noObservations;

  /// No description provided for @noObservationsHint.
  ///
  /// In fr, this message translates to:
  /// **'Analysez les photos d\'une session pour proposer des hypothèses.'**
  String get noObservationsHint;

  /// No description provided for @openPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Voir la photo'**
  String get openPhoto;

  /// No description provided for @analyzedAt.
  ///
  /// In fr, this message translates to:
  /// **'Analysé le'**
  String get analyzedAt;

  /// No description provided for @networkMapTitle.
  ///
  /// In fr, this message translates to:
  /// **'Carte réseau'**
  String get networkMapTitle;

  /// No description provided for @networksListTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réseaux'**
  String get networksListTitle;

  /// No description provided for @newNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau réseau'**
  String get newNetwork;

  /// No description provided for @editNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le réseau'**
  String get editNetwork;

  /// No description provided for @editRoute.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le tracé'**
  String get editRoute;

  /// No description provided for @pipeIdLabel.
  ///
  /// In fr, this message translates to:
  /// **'Identifiant de la conduite'**
  String get pipeIdLabel;

  /// No description provided for @materialLabel.
  ///
  /// In fr, this message translates to:
  /// **'Matériau'**
  String get materialLabel;

  /// No description provided for @materialOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get materialOther;

  /// No description provided for @materialUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Inconnu'**
  String get materialUnknown;

  /// No description provided for @diameterLabel.
  ///
  /// In fr, this message translates to:
  /// **'Diamètre'**
  String get diameterLabel;

  /// No description provided for @evidenceSection.
  ///
  /// In fr, this message translates to:
  /// **'Niveau de preuve'**
  String get evidenceSection;

  /// No description provided for @sourceTypeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Source de l\'information'**
  String get sourceTypeLabel;

  /// No description provided for @verificationStatusLabel.
  ///
  /// In fr, this message translates to:
  /// **'Statut de vérification'**
  String get verificationStatusLabel;

  /// No description provided for @sourceAiHypothesis.
  ///
  /// In fr, this message translates to:
  /// **'Hypothèse IA'**
  String get sourceAiHypothesis;

  /// No description provided for @sourceVisualObservation.
  ///
  /// In fr, this message translates to:
  /// **'Observation visuelle'**
  String get sourceVisualObservation;

  /// No description provided for @sourceEngineeringDrawing.
  ///
  /// In fr, this message translates to:
  /// **'Plan / documentation'**
  String get sourceEngineeringDrawing;

  /// No description provided for @sourceFieldVerification.
  ///
  /// In fr, this message translates to:
  /// **'Vérification terrain'**
  String get sourceFieldVerification;

  /// No description provided for @sourceGprSurvey.
  ///
  /// In fr, this message translates to:
  /// **'Relevé GPR'**
  String get sourceGprSurvey;

  /// No description provided for @knownDepthLabel.
  ///
  /// In fr, this message translates to:
  /// **'Profondeur connue'**
  String get knownDepthLabel;

  /// No description provided for @knownDepthHelp.
  ///
  /// In fr, this message translates to:
  /// **'Uniquement une valeur issue d\'un plan, d\'une mesure terrain ou d\'un relevé GPR.'**
  String get knownDepthHelp;

  /// No description provided for @depthNotAllowedHelp.
  ///
  /// In fr, this message translates to:
  /// **'Profondeur non saisissable : cette source ne permet pas de connaître la profondeur.'**
  String get depthNotAllowedHelp;

  /// No description provided for @depthReferenceLabel.
  ///
  /// In fr, this message translates to:
  /// **'Référence de la profondeur'**
  String get depthReferenceLabel;

  /// No description provided for @depthReferenceHint.
  ///
  /// In fr, this message translates to:
  /// **'N° de plan, rapport de fouille, relevé…'**
  String get depthReferenceHint;

  /// No description provided for @inspectorStatusNotice.
  ///
  /// In fr, this message translates to:
  /// **'En tant qu\'inspecteur, vous enregistrez des hypothèses. La confirmation est faite par la maintenance, le HSE ou un administrateur.'**
  String get inspectorStatusNotice;

  /// No description provided for @startPointLabel.
  ///
  /// In fr, this message translates to:
  /// **'Point de départ'**
  String get startPointLabel;

  /// No description provided for @startPointHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Vanne V12'**
  String get startPointHint;

  /// No description provided for @endPointLabel.
  ///
  /// In fr, this message translates to:
  /// **'Point d\'arrivée'**
  String get endPointLabel;

  /// No description provided for @endPointHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Regard R3'**
  String get endPointHint;

  /// No description provided for @attachedPhotos.
  ///
  /// In fr, this message translates to:
  /// **'Photos associées'**
  String get attachedPhotos;

  /// No description provided for @createAndDrawRoute.
  ///
  /// In fr, this message translates to:
  /// **'Créer et tracer le parcours'**
  String get createAndDrawRoute;

  /// No description provided for @modeLocal.
  ///
  /// In fr, this message translates to:
  /// **'Local (intérieur)'**
  String get modeLocal;

  /// No description provided for @modeGps.
  ///
  /// In fr, this message translates to:
  /// **'GPS (extérieur)'**
  String get modeGps;

  /// No description provided for @layers.
  ///
  /// In fr, this message translates to:
  /// **'Calques'**
  String get layers;

  /// No description provided for @layerDrawing.
  ///
  /// In fr, this message translates to:
  /// **'Plan importé'**
  String get layerDrawing;

  /// No description provided for @layerReferences.
  ///
  /// In fr, this message translates to:
  /// **'Points de référence'**
  String get layerReferences;

  /// No description provided for @layerRejected.
  ///
  /// In fr, this message translates to:
  /// **'Tracés rejetés'**
  String get layerRejected;

  /// No description provided for @drawRouteHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez la carte pour ajouter les points du tracé (précision 0,1 m).'**
  String get drawRouteHint;

  /// No description provided for @addReferenceHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez l\'emplacement du point de référence.'**
  String get addReferenceHint;

  /// No description provided for @routeSaved.
  ///
  /// In fr, this message translates to:
  /// **'Tracé enregistré'**
  String get routeSaved;

  /// No description provided for @saveRoute.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer le tracé'**
  String get saveRoute;

  /// No description provided for @routePoints.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun point} =1{1 point} other{{count} points}}'**
  String routePoints(int count);

  /// No description provided for @lengthLabel.
  ///
  /// In fr, this message translates to:
  /// **'Longueur'**
  String get lengthLabel;

  /// No description provided for @addMyPosition.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter ma position GPS'**
  String get addMyPosition;

  /// No description provided for @newReferencePoint.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau point de référence'**
  String get newReferencePoint;

  /// No description provided for @referenceName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get referenceName;

  /// No description provided for @referenceNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Poteau C4'**
  String get referenceNameHint;

  /// No description provided for @referenceSaved.
  ///
  /// In fr, this message translates to:
  /// **'Point de référence enregistré'**
  String get referenceSaved;

  /// No description provided for @importDrawing.
  ///
  /// In fr, this message translates to:
  /// **'Importer un plan'**
  String get importDrawing;

  /// No description provided for @drawingName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du plan'**
  String get drawingName;

  /// No description provided for @drawingNumber.
  ///
  /// In fr, this message translates to:
  /// **'N° de plan'**
  String get drawingNumber;

  /// No description provided for @drawingRevision.
  ///
  /// In fr, this message translates to:
  /// **'Indice / révision'**
  String get drawingRevision;

  /// No description provided for @drawingNotCalibrated.
  ///
  /// In fr, this message translates to:
  /// **'Plan « {name} » non calé : il n\'est pas affiché.'**
  String drawingNotCalibrated(String name);

  /// No description provided for @calibrate.
  ///
  /// In fr, this message translates to:
  /// **'Caler'**
  String get calibrate;

  /// No description provided for @calibrateDrawingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Calage du plan'**
  String get calibrateDrawingTitle;

  /// No description provided for @calibrationHelp.
  ///
  /// In fr, this message translates to:
  /// **'Touchez deux points éloignés du plan dont vous connaissez les coordonnées locales (ex. deux poteaux), puis saisissez ces coordonnées en mètres.'**
  String get calibrationHelp;

  /// No description provided for @calibrationPointN.
  ///
  /// In fr, this message translates to:
  /// **'Point de calage {n}'**
  String calibrationPointN(int n);

  /// No description provided for @calibrationPointHelp.
  ///
  /// In fr, this message translates to:
  /// **'Coordonnées locales réelles de ce point :'**
  String get calibrationPointHelp;

  /// No description provided for @calibrationResult.
  ///
  /// In fr, this message translates to:
  /// **'Échelle : {pxPerMeter} px par mètre · rotation {rotation}°'**
  String calibrationResult(String pxPerMeter, String rotation);

  /// No description provided for @calibrationSaved.
  ///
  /// In fr, this message translates to:
  /// **'Calage enregistré'**
  String get calibrationSaved;

  /// No description provided for @valCalibrationTooClose.
  ///
  /// In fr, this message translates to:
  /// **'Les deux points de calage doivent être distants d\'au moins 1 m.'**
  String get valCalibrationTooClose;

  /// No description provided for @valCalibrationIdentical.
  ///
  /// In fr, this message translates to:
  /// **'Les deux points de calage sont identiques.'**
  String get valCalibrationIdentical;

  /// No description provided for @gpsMapUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Carte GPS non configurée'**
  String get gpsMapUnavailableTitle;

  /// No description provided for @gpsMapUnavailableBody.
  ///
  /// In fr, this message translates to:
  /// **'La carte extérieure utilise Google Maps et nécessite une clé d\'API propre à votre projet (voir docs/GOOGLE_MAPS_SETUP.md). Le mode local reste disponible.'**
  String get gpsMapUnavailableBody;

  /// No description provided for @startShort.
  ///
  /// In fr, this message translates to:
  /// **'Départ'**
  String get startShort;

  /// No description provided for @endShort.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée'**
  String get endShort;

  /// No description provided for @add.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get add;

  /// No description provided for @depthUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Profondeur : non documentée'**
  String get depthUnknown;

  /// No description provided for @depthDocumented.
  ///
  /// In fr, this message translates to:
  /// **'Profondeur : {meters} m (réf. {reference})'**
  String depthDocumented(String meters, String reference);

  /// No description provided for @depthShort.
  ///
  /// In fr, this message translates to:
  /// **'prof. {meters} m'**
  String depthShort(String meters);

  /// No description provided for @noRouteYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun tracé : utilisez « Modifier le tracé ».'**
  String get noRouteYet;

  /// No description provided for @segmentN.
  ///
  /// In fr, this message translates to:
  /// **'Tronçon {n}'**
  String segmentN(int n);

  /// No description provided for @inheritedFromNetwork.
  ///
  /// In fr, this message translates to:
  /// **'hérité du réseau'**
  String get inheritedFromNetwork;

  /// No description provided for @setEvidence.
  ///
  /// In fr, this message translates to:
  /// **'Preuve du tronçon'**
  String get setEvidence;

  /// No description provided for @segmentSaved.
  ///
  /// In fr, this message translates to:
  /// **'Preuve du tronçon enregistrée'**
  String get segmentSaved;

  /// No description provided for @detachedSegments.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 tronçon documenté ne correspond plus au tracé actuel.} other{{count} tronçons documentés ne correspondent plus au tracé actuel.}}'**
  String detachedSegments(int count);

  /// No description provided for @noNetworks.
  ///
  /// In fr, this message translates to:
  /// **'Aucun réseau'**
  String get noNetworks;

  /// No description provided for @valDepthRequiresSource.
  ///
  /// In fr, this message translates to:
  /// **'Une profondeur ne peut provenir que d\'un plan, d\'une vérification terrain ou d\'un relevé GPR.'**
  String get valDepthRequiresSource;

  /// No description provided for @valDepthReferenceRequired.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez la référence de la profondeur (plan, rapport…).'**
  String get valDepthReferenceRequired;

  /// No description provided for @valDepthOutOfRange.
  ///
  /// In fr, this message translates to:
  /// **'Profondeur invalide (0 à 50 m).'**
  String get valDepthOutOfRange;

  /// No description provided for @valAiCannotBeConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Une hypothèse IA ne peut pas être documentée ni vérifiée : changez la source.'**
  String get valAiCannotBeConfirmed;

  /// No description provided for @valDiameterOutOfRange.
  ///
  /// In fr, this message translates to:
  /// **'Diamètre invalide.'**
  String get valDiameterOutOfRange;

  /// No description provided for @valRouteNeeds2Points.
  ///
  /// In fr, this message translates to:
  /// **'Un tracé nécessite au moins 2 points.'**
  String get valRouteNeeds2Points;

  /// No description provided for @invalidNumber.
  ///
  /// In fr, this message translates to:
  /// **'Nombre invalide'**
  String get invalidNumber;

  /// No description provided for @filterAllMasc.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get filterAllMasc;

  /// No description provided for @allMaterials.
  ///
  /// In fr, this message translates to:
  /// **'Tous les matériaux'**
  String get allMaterials;

  /// No description provided for @hseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Risques HSE'**
  String get hseTitle;

  /// No description provided for @riskZonesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Zones à risque'**
  String get riskZonesTitle;

  /// No description provided for @correctiveActionsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Actions correctives'**
  String get correctiveActionsTitle;

  /// No description provided for @newZone.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle zone à risque'**
  String get newZone;

  /// No description provided for @createZone.
  ///
  /// In fr, this message translates to:
  /// **'Créer la zone'**
  String get createZone;

  /// No description provided for @zoneCreated.
  ///
  /// In fr, this message translates to:
  /// **'Zone {code} créée'**
  String zoneCreated(String code);

  /// No description provided for @zoneCode.
  ///
  /// In fr, this message translates to:
  /// **'Code de la zone'**
  String get zoneCode;

  /// No description provided for @zoneName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la zone'**
  String get zoneName;

  /// No description provided for @zoneTypeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Type de zone'**
  String get zoneTypeLabel;

  /// No description provided for @riskLevelLabel.
  ///
  /// In fr, this message translates to:
  /// **'Niveau de risque'**
  String get riskLevelLabel;

  /// No description provided for @riskLow.
  ///
  /// In fr, this message translates to:
  /// **'Faible'**
  String get riskLow;

  /// No description provided for @riskMedium.
  ///
  /// In fr, this message translates to:
  /// **'Moyen'**
  String get riskMedium;

  /// No description provided for @riskHigh.
  ///
  /// In fr, this message translates to:
  /// **'Élevé'**
  String get riskHigh;

  /// No description provided for @riskCritical.
  ///
  /// In fr, this message translates to:
  /// **'Critique'**
  String get riskCritical;

  /// No description provided for @zoneDrillingProhibited.
  ///
  /// In fr, this message translates to:
  /// **'Interdiction de perçage'**
  String get zoneDrillingProhibited;

  /// No description provided for @zoneUndergroundUtility.
  ///
  /// In fr, this message translates to:
  /// **'Réseau enterré'**
  String get zoneUndergroundUtility;

  /// No description provided for @zoneOpen.
  ///
  /// In fr, this message translates to:
  /// **'Active'**
  String get zoneOpen;

  /// No description provided for @zoneClosed.
  ///
  /// In fr, this message translates to:
  /// **'Levée'**
  String get zoneClosed;

  /// No description provided for @closeZone.
  ///
  /// In fr, this message translates to:
  /// **'Lever la zone'**
  String get closeZone;

  /// No description provided for @reopenZone.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver la zone'**
  String get reopenZone;

  /// No description provided for @corridorBuffer.
  ///
  /// In fr, this message translates to:
  /// **'Corridor ±{meters} m'**
  String corridorBuffer(String meters);

  /// No description provided for @corridorDescription.
  ///
  /// In fr, this message translates to:
  /// **'Corridor d\'interdiction de ±{meters} m autour du tracé du réseau (tracé figé à la création de la zone).'**
  String corridorDescription(String meters);

  /// No description provided for @polygonDescription.
  ///
  /// In fr, this message translates to:
  /// **'Zone tracée sur la carte ({count} sommets).'**
  String polygonDescription(int count);

  /// No description provided for @openActionsCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 action en cours} other{{count} actions en cours}}'**
  String openActionsCount(int count);

  /// No description provided for @createCorridor.
  ///
  /// In fr, this message translates to:
  /// **'Corridor d\'interdiction'**
  String get createCorridor;

  /// No description provided for @corridorDefaultName.
  ///
  /// In fr, this message translates to:
  /// **'Interdiction de perçage – {pipeId}'**
  String corridorDefaultName(String pipeId);

  /// No description provided for @bufferLabel.
  ///
  /// In fr, this message translates to:
  /// **'Largeur de part et d\'autre'**
  String get bufferLabel;

  /// No description provided for @bufferHelp.
  ///
  /// In fr, this message translates to:
  /// **'Distance de sécurité de chaque côté du tracé (les tracés sont approximatifs).'**
  String get bufferHelp;

  /// No description provided for @valBufferOutOfRange.
  ///
  /// In fr, this message translates to:
  /// **'Largeur invalide (0 à 20 m).'**
  String get valBufferOutOfRange;

  /// No description provided for @valPolygonNeeds3Points.
  ///
  /// In fr, this message translates to:
  /// **'Une zone nécessite au moins 3 points.'**
  String get valPolygonNeeds3Points;

  /// No description provided for @drawZoneHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez la carte pour tracer le contour de la zone (3 points minimum).'**
  String get drawZoneHint;

  /// No description provided for @layerZones.
  ///
  /// In fr, this message translates to:
  /// **'Zones à risque'**
  String get layerZones;

  /// No description provided for @checkDrillingPoint.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier un point de perçage'**
  String get checkDrillingPoint;

  /// No description provided for @drillCheckHint.
  ///
  /// In fr, this message translates to:
  /// **'Touchez l\'emplacement du perçage prévu.'**
  String get drillCheckHint;

  /// No description provided for @drillPoint.
  ///
  /// In fr, this message translates to:
  /// **'Point de perçage'**
  String get drillPoint;

  /// No description provided for @networkAtDistance.
  ///
  /// In fr, this message translates to:
  /// **'{pipeId} à {meters} m'**
  String networkAtDistance(String pipeId, String meters);

  /// No description provided for @drillNothingRecordedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune zone ni réseau enregistré à moins de 2 m'**
  String get drillNothingRecordedTitle;

  /// No description provided for @drillNothingRecordedBody.
  ///
  /// In fr, this message translates to:
  /// **'Cela ne garantit pas l\'absence de réseau : les tracés de l\'application sont incomplets ou estimés. La vérification sur site et l\'autorisation de perçage restent obligatoires.'**
  String get drillNothingRecordedBody;

  /// No description provided for @showClosedZones.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les zones levées'**
  String get showClosedZones;

  /// No description provided for @noZones.
  ///
  /// In fr, this message translates to:
  /// **'Aucune zone à risque'**
  String get noZones;

  /// No description provided for @noActions.
  ///
  /// In fr, this message translates to:
  /// **'Aucune action'**
  String get noActions;

  /// No description provided for @newAction.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle action'**
  String get newAction;

  /// No description provided for @actionTitleLabel.
  ///
  /// In fr, this message translates to:
  /// **'Action à réaliser'**
  String get actionTitleLabel;

  /// No description provided for @actionTitleHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : Marquer la zone au sol'**
  String get actionTitleHint;

  /// No description provided for @assignToMe.
  ///
  /// In fr, this message translates to:
  /// **'Je suis responsable de cette action'**
  String get assignToMe;

  /// No description provided for @responsibleLabel.
  ///
  /// In fr, this message translates to:
  /// **'Responsable'**
  String get responsibleLabel;

  /// No description provided for @deadlineLabel.
  ///
  /// In fr, this message translates to:
  /// **'Échéance'**
  String get deadlineLabel;

  /// No description provided for @actionOpen.
  ///
  /// In fr, this message translates to:
  /// **'À faire'**
  String get actionOpen;

  /// No description provided for @actionInProgress.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get actionInProgress;

  /// No description provided for @actionDone.
  ///
  /// In fr, this message translates to:
  /// **'Réalisée'**
  String get actionDone;

  /// No description provided for @actionValidated.
  ///
  /// In fr, this message translates to:
  /// **'Validée'**
  String get actionValidated;

  /// No description provided for @actionCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulée'**
  String get actionCancelled;

  /// No description provided for @actionOverdue.
  ///
  /// In fr, this message translates to:
  /// **'En retard'**
  String get actionOverdue;

  /// No description provided for @actionsActive.
  ///
  /// In fr, this message translates to:
  /// **'À traiter'**
  String get actionsActive;

  /// No description provided for @actionsCompleted.
  ///
  /// In fr, this message translates to:
  /// **'Terminées'**
  String get actionsCompleted;

  /// No description provided for @startAction.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer'**
  String get startAction;

  /// No description provided for @markDone.
  ///
  /// In fr, this message translates to:
  /// **'Marquer réalisée'**
  String get markDone;

  /// No description provided for @validateAction.
  ///
  /// In fr, this message translates to:
  /// **'Valider'**
  String get validateAction;

  /// No description provided for @reopen.
  ///
  /// In fr, this message translates to:
  /// **'Rouvrir'**
  String get reopen;

  /// No description provided for @cancelAction.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l\'action'**
  String get cancelAction;

  /// No description provided for @inspectionComments.
  ///
  /// In fr, this message translates to:
  /// **'Commentaires d\'inspection'**
  String get inspectionComments;

  /// No description provided for @noComments.
  ///
  /// In fr, this message translates to:
  /// **'Aucun commentaire'**
  String get noComments;

  /// No description provided for @addInspectionComment.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un commentaire d\'inspection'**
  String get addInspectionComment;

  /// No description provided for @arDisclaimer.
  ///
  /// In fr, this message translates to:
  /// **'La réalité augmentée positionne des informations déjà enregistrées (tracés, zones). Elle ne détecte rien sous le béton ; la précision dépend de l\'alignement.'**
  String get arDisclaimer;

  /// No description provided for @arUnavailableTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réalité augmentée indisponible'**
  String get arUnavailableTitle;

  /// No description provided for @arUnavailablePlatform.
  ///
  /// In fr, this message translates to:
  /// **'Cette version propose la réalité augmentée sur iPhone / iPad (ARKit). Sur Android, aucune extension ARCore maintenue n\'est encore compatible : utilisez la carte réseau 2D.'**
  String get arUnavailablePlatform;

  /// No description provided for @arUnavailableDevice.
  ///
  /// In fr, this message translates to:
  /// **'Cet appareil ne prend pas en charge le suivi ARKit.'**
  String get arUnavailableDevice;

  /// No description provided for @arWouldShow.
  ///
  /// In fr, this message translates to:
  /// **'Éléments affichables : {networks} réseau(x) et {zones} zone(s) à risque active(s).'**
  String arWouldShow(int networks, int zones);

  /// No description provided for @openNetworkMap.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir la carte réseau'**
  String get openNetworkMap;

  /// No description provided for @arChooseReferences.
  ///
  /// In fr, this message translates to:
  /// **'Points d\'alignement'**
  String get arChooseReferences;

  /// No description provided for @arChooseReferencesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez au moins deux points de référence éloignés, accessibles au sol (poteaux, angles). Vous toucherez ensuite leur position réelle à l\'écran.'**
  String get arChooseReferencesHelp;

  /// No description provided for @arNeedReferences.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez d\'abord au moins deux points de référence sur la carte réseau.'**
  String get arNeedReferences;

  /// No description provided for @arStartAlignment.
  ///
  /// In fr, this message translates to:
  /// **'Démarrer l\'alignement'**
  String get arStartAlignment;

  /// No description provided for @arTapReference.
  ///
  /// In fr, this message translates to:
  /// **'Touchez le sol au pied de « {name} ».'**
  String arTapReference(String name);

  /// No description provided for @arTapMarker.
  ///
  /// In fr, this message translates to:
  /// **'Touchez le sol à l\'emplacement du repère.'**
  String get arTapMarker;

  /// No description provided for @arAlignmentQuality.
  ///
  /// In fr, this message translates to:
  /// **'Écart d\'alignement : {cm} cm ({count} points)'**
  String arAlignmentQuality(String cm, int count);

  /// No description provided for @arAlignmentPoor.
  ///
  /// In fr, this message translates to:
  /// **'Alignement imprécis : refaites-le avant de vous fier aux positions.'**
  String get arAlignmentPoor;

  /// No description provided for @arPlaceMarker.
  ///
  /// In fr, this message translates to:
  /// **'Placer un repère'**
  String get arPlaceMarker;

  /// No description provided for @arRealign.
  ///
  /// In fr, this message translates to:
  /// **'Réaligner'**
  String get arRealign;

  /// No description provided for @arEstimated.
  ///
  /// In fr, this message translates to:
  /// **'Estimé (suspecté)'**
  String get arEstimated;

  /// No description provided for @arRiskAreas.
  ///
  /// In fr, this message translates to:
  /// **'Zones à risque'**
  String get arRiskAreas;

  /// No description provided for @markerFromAr.
  ///
  /// In fr, this message translates to:
  /// **'Repère placé en réalité augmentée'**
  String get markerFromAr;

  /// No description provided for @reportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rapport d\'inspection des réseaux enterrés'**
  String get reportTitle;

  /// No description provided for @reportNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun élément.'**
  String get reportNone;

  /// No description provided for @reportGenerated.
  ///
  /// In fr, this message translates to:
  /// **'Généré le {date}'**
  String reportGenerated(String date);

  /// No description provided for @reportField.
  ///
  /// In fr, this message translates to:
  /// **'Rubrique'**
  String get reportField;

  /// No description provided for @reportValue.
  ///
  /// In fr, this message translates to:
  /// **'Valeur'**
  String get reportValue;

  /// No description provided for @reportReference.
  ///
  /// In fr, this message translates to:
  /// **'Référence'**
  String get reportReference;

  /// No description provided for @reportDate.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get reportDate;

  /// No description provided for @reportPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période'**
  String get reportPeriod;

  /// No description provided for @reportDisclaimer.
  ///
  /// In fr, this message translates to:
  /// **'Ce rapport distingue les observations visuelles, les hypothèses générées par analyse d\'image, les informations issues de plans et les vérifications physiques. Les hypothèses et tracés estimés ne constituent pas une détection de canalisation sous le béton. Aucune profondeur n\'est indiquée sans source validée.'**
  String get reportDisclaimer;

  /// No description provided for @reportSummary.
  ///
  /// In fr, this message translates to:
  /// **'Synthèse'**
  String get reportSummary;

  /// No description provided for @reportItem.
  ///
  /// In fr, this message translates to:
  /// **'Élément'**
  String get reportItem;

  /// No description provided for @reportCount.
  ///
  /// In fr, this message translates to:
  /// **'Nombre'**
  String get reportCount;

  /// No description provided for @reportMapNote.
  ///
  /// In fr, this message translates to:
  /// **'Carte en coordonnées locales du site (mètres). Couleurs : orange suspecté, bleu documenté, vert vérifié, gris rejeté ; rouge : zones à risque.'**
  String get reportMapNote;

  /// No description provided for @reportObservations.
  ///
  /// In fr, this message translates to:
  /// **'Observations visuelles et hypothèses'**
  String get reportObservations;

  /// No description provided for @reportOrigin.
  ///
  /// In fr, this message translates to:
  /// **'Origine'**
  String get reportOrigin;

  /// No description provided for @reviewStatusLabel.
  ///
  /// In fr, this message translates to:
  /// **'Examen'**
  String get reviewStatusLabel;

  /// No description provided for @reportAiNote.
  ///
  /// In fr, this message translates to:
  /// **'Scores d\'analyse automatique : heuristiques et non calibrés, ils classent des hypothèses et ne sont pas des probabilités.'**
  String get reportAiNote;

  /// No description provided for @reportStatus.
  ///
  /// In fr, this message translates to:
  /// **'Statut'**
  String get reportStatus;

  /// No description provided for @reportPhotos.
  ///
  /// In fr, this message translates to:
  /// **'Photographies'**
  String get reportPhotos;

  /// No description provided for @reportOtherMedia.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 autre média (vidéo ou photo non reproduite), identifié par son empreinte :} other{{count} autres médias (vidéos ou photos non reproduites), identifiés par leur empreinte :}}'**
  String reportOtherMedia(int count);

  /// No description provided for @reportSignatures.
  ///
  /// In fr, this message translates to:
  /// **'Signatures'**
  String get reportSignatures;

  /// No description provided for @reportSignName.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get reportSignName;

  /// No description provided for @reportSignature.
  ///
  /// In fr, this message translates to:
  /// **'Signature'**
  String get reportSignature;

  /// No description provided for @reportsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rapports PDF'**
  String get reportsTitle;

  /// No description provided for @newReport.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau rapport'**
  String get newReport;

  /// No description provided for @generateReport.
  ///
  /// In fr, this message translates to:
  /// **'Générer le rapport'**
  String get generateReport;

  /// No description provided for @generatingReport.
  ///
  /// In fr, this message translates to:
  /// **'Génération du rapport…'**
  String get generatingReport;

  /// No description provided for @reportReady.
  ///
  /// In fr, this message translates to:
  /// **'Rapport {reference} enregistré'**
  String reportReady(String reference);

  /// No description provided for @noReports.
  ///
  /// In fr, this message translates to:
  /// **'Aucun rapport'**
  String get noReports;

  /// No description provided for @reportIncludePhotos.
  ///
  /// In fr, this message translates to:
  /// **'Inclure les photos'**
  String get reportIncludePhotos;

  /// No description provided for @reportPeriodHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les sessions de scan démarrées dans la période sont incluses. Réseaux, zones et actions : état actuel du site.'**
  String get reportPeriodHelp;

  /// No description provided for @openReport.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir / partager'**
  String get openReport;

  /// No description provided for @reportFingerprint.
  ///
  /// In fr, this message translates to:
  /// **'Empreinte SHA-256 du PDF'**
  String get reportFingerprint;

  /// No description provided for @choosePeriod.
  ///
  /// In fr, this message translates to:
  /// **'Choisir la période'**
  String get choosePeriod;

  /// No description provided for @reportPhotoLimit.
  ///
  /// In fr, this message translates to:
  /// **'Au plus {count} photos sont reproduites ; les autres sont listées avec leur empreinte.'**
  String reportPhotoLimit(int count);

  /// No description provided for @reportGridStep.
  ///
  /// In fr, this message translates to:
  /// **'Quadrillage :'**
  String get reportGridStep;

  /// No description provided for @pendingUploads.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 média capturé n\'a pas encore été envoyé.} other{{count} médias capturés n\'ont pas encore été envoyés.}}'**
  String pendingUploads(int count);

  /// No description provided for @sendNow.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer maintenant'**
  String get sendNow;

  /// No description provided for @pendingSent.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun média envoyé (réseau indisponible ?)} =1{1 média envoyé} other{{count} médias envoyés}}'**
  String pendingSent(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
