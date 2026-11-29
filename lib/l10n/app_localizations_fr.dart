// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'UNDERGROUND SCAN AI';

  @override
  String get appTagline => 'Investigation des réseaux enterrés & gestion HSE';

  @override
  String get splashLoading => 'Initialisation…';

  @override
  String get loginTitle => 'Connexion';

  @override
  String get loginSubtitle => 'Accédez à votre espace d\'inspection';

  @override
  String get emailLabel => 'Adresse e-mail';

  @override
  String get passwordLabel => 'Mot de passe';

  @override
  String get signIn => 'Se connecter';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get emailRequired => 'L\'adresse e-mail est obligatoire';

  @override
  String get emailInvalid => 'Adresse e-mail invalide';

  @override
  String get passwordRequired => 'Le mot de passe est obligatoire';

  @override
  String passwordTooShort(int count) {
    return 'Au moins $count caractères';
  }

  @override
  String get errorInvalidCredentials => 'E-mail ou mot de passe incorrect';

  @override
  String get errorUnavailableInDemo =>
      'Fonction indisponible en mode démonstration : elle nécessite Firebase (phase 2).';

  @override
  String get errorNetwork => 'Erreur réseau. Vérifiez votre connexion.';

  @override
  String get errorUnknown => 'Une erreur inattendue s\'est produite.';

  @override
  String get demoModeTitle => 'Mode démonstration local';

  @override
  String demoModeBody(String password) {
    return 'Firebase n\'est pas encore configuré (phase 2). La connexion utilise des comptes de démonstration stockés localement. Mot de passe commun : $password';
  }

  @override
  String get demoAccountsTitle => 'Comptes de démonstration';

  @override
  String get useThisAccount => 'Utiliser ce compte';

  @override
  String get forgotPasswordTitle => 'Réinitialiser le mot de passe';

  @override
  String get forgotPasswordBody =>
      'Saisissez votre adresse e-mail. Un lien de réinitialisation vous sera envoyé.';

  @override
  String get sendResetLink => 'Envoyer le lien';

  @override
  String resetLinkSent(String email) {
    return 'Si un compte existe pour $email, un lien de réinitialisation a été envoyé.';
  }

  @override
  String get backToLogin => 'Retour à la connexion';

  @override
  String get roleAdministrator => 'Administrateur';

  @override
  String get roleMaintenance => 'Maintenance';

  @override
  String get roleHse => 'HSE';

  @override
  String get roleInspector => 'Inspecteur';

  @override
  String get dashboardTitle => 'Tableau de bord';

  @override
  String greeting(String name) {
    return 'Bonjour, $name';
  }

  @override
  String get dashboardSubtitle =>
      'Synthèse des inspections de réseaux enterrés';

  @override
  String get hseWarning =>
      'AVERTISSEMENT : Réseau enterré possible. Ne pas percer avant vérification et autorisation.';

  @override
  String get demoDataBanner =>
      'Données de démonstration affichées : elles ne correspondent à aucune inspection réelle.';

  @override
  String get demoBadge => 'DÉMO';

  @override
  String get keyIndicators => 'Indicateurs clés';

  @override
  String get statInspections => 'Inspections';

  @override
  String get statScanSessions => 'Sessions de scan';

  @override
  String get statSuspectedLocations => 'Emplacements suspectés';

  @override
  String get statSuspectedHint => 'Hypothèses non confirmées';

  @override
  String get statVerifiedNetworks => 'Réseaux vérifiés';

  @override
  String get statVerifiedHint => 'Vérification physique';

  @override
  String get statOpenRiskZones => 'Zones à risque ouvertes';

  @override
  String get evidenceLevels => 'Niveaux de preuve';

  @override
  String get evidenceLevelsHint =>
      'Un smartphone ne voit pas à travers le béton. Chaque information est classée selon sa source.';

  @override
  String get statusSuspected => 'Suspecté';

  @override
  String get statusDocumented => 'Documenté';

  @override
  String get statusPhysicallyVerified => 'Vérifié physiquement';

  @override
  String get statusRejected => 'Rejeté';

  @override
  String get modules => 'Modules';

  @override
  String get moduleScanner => 'Scanner';

  @override
  String get moduleAiAnalysis => 'Analyse IA';

  @override
  String get moduleNetworkMap => 'Carte réseau';

  @override
  String get moduleAr => 'Réalité augmentée';

  @override
  String get moduleHse => 'Risques HSE';

  @override
  String get moduleHistory => 'Historique';

  @override
  String get moduleReports => 'Rapports PDF';

  @override
  String availableInPhase(int phase) {
    return 'Phase $phase';
  }

  @override
  String moduleNotYetAvailable(int phase) {
    return 'Module prévu en phase $phase — pas encore disponible';
  }

  @override
  String get recentActivities => 'Activités récentes';

  @override
  String get noActivities => 'Aucune activité enregistrée';

  @override
  String get noActivitiesHint =>
      'Les inspections et sessions de scan apparaîtront ici.';

  @override
  String get activityInspection => 'Inspection';

  @override
  String get activityScanSession => 'Session de scan';

  @override
  String get activityRiskZone => 'Zone à risque';

  @override
  String get activityNetwork => 'Réseau';

  @override
  String get activityReport => 'Rapport';

  @override
  String get loadError => 'Impossible de charger les données.';

  @override
  String get retry => 'Réessayer';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get account => 'Compte';

  @override
  String get language => 'Langue';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageArabic => 'العربية';

  @override
  String get theme => 'Thème';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get demoData => 'Données de démonstration';

  @override
  String get demoDataDescription =>
      'Afficher un jeu de données fictif, clairement marqué DÉMO, pour présenter l\'application.';

  @override
  String get about => 'À propos';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get signOutConfirm => 'Voulez-vous vraiment vous déconnecter ?';

  @override
  String get cancel => 'Annuler';

  @override
  String get errorAccountNotActivated =>
      'Compte en attente d\'activation : un administrateur doit vous attribuer un rôle.';

  @override
  String get errorAccountDisabled =>
      'Ce compte a été désactivé. Contactez un administrateur.';

  @override
  String get errorTooManyRequests =>
      'Trop de tentatives. Réessayez dans quelques minutes.';

  @override
  String get backend => 'Serveur de données';

  @override
  String backendFirebase(String projectId) {
    return 'Firebase — projet $projectId';
  }

  @override
  String backendFirebaseEmulator(String projectId) {
    return 'Émulateur Firebase local — projet $projectId';
  }

  @override
  String get backendDemo => 'Mode démonstration local (aucune donnée envoyée)';

  @override
  String get administration => 'Administration';

  @override
  String get manageUsers => 'Gestion des utilisateurs';

  @override
  String get manageUsersSubtitle => 'Rôles et accès des comptes';

  @override
  String get usersTitle => 'Utilisateurs';

  @override
  String get userAdminDemoNotice =>
      'Mode démonstration : la liste des comptes de démonstration est en lecture seule. La gestion des rôles nécessite Firebase.';

  @override
  String get roleNone => 'Aucun rôle (en attente)';

  @override
  String get roleLabel => 'Rôle';

  @override
  String get accountActive => 'Compte actif';

  @override
  String get accountInactive => 'Compte désactivé';

  @override
  String get you => 'vous';

  @override
  String get roleUpdated =>
      'Rôle mis à jour. Il s\'appliquera à la prochaine connexion de l\'utilisateur.';

  @override
  String get accountStatusUpdated => 'Statut du compte mis à jour.';

  @override
  String get noUsers => 'Aucun utilisateur';

  @override
  String get userAdminPermissionDenied =>
      'Action refusée : réservée aux administrateurs.';

  @override
  String get userAdminInvalid => 'Requête invalide.';

  @override
  String get userAdminSelfLockout =>
      'Vous ne pouvez pas retirer vos propres droits d\'administrateur ni désactiver votre compte.';

  @override
  String get sitesTitle => 'Sites';

  @override
  String get selectSite => 'Choisir un site';

  @override
  String get noSiteSelected => 'Aucun site sélectionné';

  @override
  String get activeSite => 'Site actif';

  @override
  String get newSite => 'Nouveau site';

  @override
  String get siteName => 'Nom du site';

  @override
  String get companyName => 'Entreprise';

  @override
  String get siteAddress => 'Adresse';

  @override
  String get siteLocalOrigin => 'Origine des coordonnées locales';

  @override
  String get siteLocalOriginHint =>
      'Ex. : angle NE du poteau C4, niveau du sol';

  @override
  String get recordGpsPosition => 'Enregistrer ma position GPS';

  @override
  String gpsRecorded(String meters) {
    return 'Position GPS enregistrée (±$meters m)';
  }

  @override
  String get create => 'Créer';

  @override
  String get save => 'Enregistrer';

  @override
  String get fieldRequired => 'Champ obligatoire';

  @override
  String get noSites => 'Aucun site';

  @override
  String get noSitesAdminHint => 'Créez le premier site de l\'usine.';

  @override
  String get noSitesUserHint =>
      'Aucun site n\'existe encore. Un administrateur doit en créer un.';

  @override
  String get siteCreated => 'Site créé';

  @override
  String get demoSiteNotice =>
      'Site de démonstration : les données restent en mémoire et disparaissent à la fermeture de l\'application.';

  @override
  String get gpsUnavailable => 'GPS indisponible';

  @override
  String get gpsServiceDisabled => 'Localisation désactivée sur l\'appareil';

  @override
  String get gpsPermissionDenied => 'Autorisation de localisation refusée';

  @override
  String get gpsPermissionDeniedForever =>
      'Localisation refusée (à autoriser dans les réglages)';

  @override
  String get gpsTimeout =>
      'Aucune position GPS obtenue (fréquent en intérieur)';

  @override
  String gpsAccuracy(String meters) {
    return '±$meters m';
  }

  @override
  String get newScanSession => 'Nouvelle session de scan';

  @override
  String get areaDescription => 'Zone inspectée';

  @override
  String get areaDescriptionHint => 'Ex. : Entrepôt B, travée 3';

  @override
  String get notesLabel => 'Notes';

  @override
  String get startSession => 'Démarrer la session';

  @override
  String sessionStartedNoGps(String reason) {
    return 'Session créée sans position : $reason';
  }

  @override
  String get capturePhoto => 'Prendre une photo';

  @override
  String get startVideo => 'Démarrer la vidéo';

  @override
  String get stopVideo => 'Arrêter la vidéo';

  @override
  String get flash => 'Flash';

  @override
  String get flashOff => 'Flash désactivé';

  @override
  String get flashAuto => 'Flash automatique';

  @override
  String get flashOn => 'Flash activé';

  @override
  String get torch => 'Lampe torche';

  @override
  String get cameraUnavailable => 'Aucune caméra disponible sur cet appareil.';

  @override
  String get cameraPermissionDenied =>
      'Accès à la caméra refusé. Autorisez-le dans les réglages.';

  @override
  String cameraError(String code) {
    return 'Erreur caméra : $code';
  }

  @override
  String get importFromGallery => 'Importer depuis la galerie';

  @override
  String get uploading => 'Envoi…';

  @override
  String get uploadFailed => 'Échec de l\'envoi';

  @override
  String savedMediaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count médias enregistrés',
      one: '1 média enregistré',
      zero: 'Aucun média enregistré',
    );
    return '$_temp0';
  }

  @override
  String get finish => 'Terminer';

  @override
  String videoLimit(int seconds) {
    return 'Vidéo limitée à $seconds s';
  }

  @override
  String get cameraNotice =>
      'La caméra documente la surface visible. Elle ne détecte pas les canalisations sous le béton.';

  @override
  String get errorFileTooLarge => 'Fichier trop volumineux';

  @override
  String get errorUnsupportedType => 'Type de fichier non pris en charge';

  @override
  String get errorEmptyFile => 'Fichier vide';

  @override
  String get sessionOpen => 'En cours';

  @override
  String get sessionClosed => 'Clôturée';

  @override
  String get closeSession => 'Clôturer la session';

  @override
  String get closeSessionConfirm =>
      'Clôturer cette session ? Aucun média ne pourra plus y être ajouté.';

  @override
  String get resumeCapture => 'Reprendre la capture';

  @override
  String get startedAt => 'Début';

  @override
  String get endedAt => 'Fin';

  @override
  String get inspector => 'Inspecteur';

  @override
  String get positionLabel => 'Position';

  @override
  String get notAvailable => 'Non disponible';

  @override
  String get mediaTitle => 'Médias';

  @override
  String get noMedia => 'Aucun média';

  @override
  String get sourceGallery => 'Importé (galerie)';

  @override
  String get sourceCamera => 'Caméra de l\'application';

  @override
  String get sha256Label => 'Empreinte SHA-256';

  @override
  String get sizeLabel => 'Taille';

  @override
  String get capturedAt => 'Capturé le';

  @override
  String get importedAt => 'Importé le';

  @override
  String get annotate => 'Annoter';

  @override
  String annotationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count annotations',
      one: '1 annotation',
      zero: 'Aucune annotation',
    );
    return '$_temp0';
  }

  @override
  String get videoPlaybackUnavailable =>
      'Lecture vidéo indisponible ici (démonstration sur navigateur).';

  @override
  String get showAnnotations => 'Afficher les annotations';

  @override
  String get annotationTitle => 'Annotation';

  @override
  String get toolFreehand => 'Main levée';

  @override
  String get toolArrow => 'Flèche';

  @override
  String get toolCircle => 'Cercle';

  @override
  String get toolLabel => 'Texte';

  @override
  String get undo => 'Annuler la dernière';

  @override
  String get clearAll => 'Tout effacer';

  @override
  String get labelText => 'Texte de l\'étiquette';

  @override
  String get annotationNotice =>
      'Les annotations sont enregistrées à part : la photo originale n\'est jamais modifiée.';

  @override
  String get annotationsSaved => 'Annotations enregistrées';

  @override
  String get color => 'Couleur';

  @override
  String get discardChangesQuestion =>
      'Abandonner les modifications non enregistrées ?';

  @override
  String get discard => 'Abandonner';

  @override
  String get ok => 'OK';

  @override
  String get historyTitle => 'Historique des scans';

  @override
  String get searchHint => 'Rechercher (référence, zone, notes, inspecteur)';

  @override
  String get filterAll => 'Toutes';

  @override
  String get filterMine => 'Mes sessions';

  @override
  String get period7 => '7 jours';

  @override
  String get period30 => '30 jours';

  @override
  String get periodAll => 'Toute période';

  @override
  String get noSessions => 'Aucune session';

  @override
  String get noSessionsHint =>
      'Les sessions de scan de ce site apparaîtront ici.';

  @override
  String get noSessionsMatch => 'Aucune session ne correspond aux filtres.';

  @override
  String mediaCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count médias',
      one: '1 média',
      zero: 'Aucun média',
    );
    return '$_temp0';
  }

  @override
  String get errorConcurrent =>
      'Cet élément a été modifié entre-temps. Les données ont été rechargées, réessayez.';

  @override
  String get errorPermission => 'Action non autorisée pour votre rôle.';

  @override
  String errorValidation(String details) {
    return 'Données invalides : $details';
  }

  @override
  String get sessionNotFound => 'Session introuvable';

  @override
  String get selectSiteFirst => 'Choisissez d\'abord un site.';

  @override
  String get manageSites => 'Gérer les sites';

  @override
  String get sourceLabel => 'Source';

  @override
  String get filterClosed => 'Clôturées';

  @override
  String get filterOpen => 'En cours';

  @override
  String get indicatorInspectionCover => 'Tampon / regard circulaire';

  @override
  String get indicatorManhole => 'Regard de visite';

  @override
  String get indicatorConcreteRepair => 'Reprise de béton';

  @override
  String get indicatorSurfaceCrack => 'Fissure ou joint';

  @override
  String get indicatorWaterStain => 'Trace d\'humidité possible';

  @override
  String get indicatorPipeAccessPoint =>
      'Point d\'accès visible à une canalisation';

  @override
  String get indicatorSurfaceMarking => 'Marquage au sol';

  @override
  String get descInspectionCover =>
      'Contour circulaire détecté : possible tampon ou regard rond.';

  @override
  String get descManhole => 'Regard de visite visible en surface.';

  @override
  String get descConcreteRepair =>
      'Zone de béton repris (texture ou teinte différente).';

  @override
  String get descSurfaceCrack =>
      'Ligne sombre et fine : fissure ou joint possible.';

  @override
  String get descWaterStain =>
      'Zone sombre diffuse : possible trace d\'humidité.';

  @override
  String get descPipeAccessPoint =>
      'Accès visible à une conduite (bouche, regard ouvert, sortie).';

  @override
  String descSurfaceMarking(String colour) {
    return 'Marquage peint au sol ($colour).';
  }

  @override
  String get actionCover =>
      'Vérifier sur les plans ; ouvrir uniquement avec autorisation et inspecter à la caméra pour identifier la canalisation et sa profondeur.';

  @override
  String get actionConcreteRepair =>
      'Consulter l\'historique des travaux : une reprise linéaire peut correspondre à une ancienne tranchée de canalisation.';

  @override
  String get actionCrack =>
      'Mesurer et suivre la fissure, contrôler l\'humidité. Ne pas percer à proximité sans vérification.';

  @override
  String get actionWaterStain =>
      'Mesurer l\'humidité (humidimètre), rechercher une fuite et comparer avec les plans du réseau.';

  @override
  String get actionAccessPoint =>
      'Identifier la conduite (matériau, diamètre) et reporter sa position sur la carte réseau.';

  @override
  String get actionMarking =>
      'Identifier la signification du marquage auprès de la maintenance ou sur les plans.';

  @override
  String get colourRed => 'rouge';

  @override
  String get colourOrange => 'orange';

  @override
  String get colourYellow => 'jaune';

  @override
  String get colourGreen => 'vert';

  @override
  String get colourBlue => 'bleu';

  @override
  String get colourPurple => 'violet';

  @override
  String get aiAnalysisTitle => 'Analyse IA';

  @override
  String get analyzeImage => 'Analyser';

  @override
  String get aiDisclaimer =>
      'Hypothèses générées à partir d\'indices visibles en surface. Elles ne confirment pas la présence, le tracé ni la profondeur d\'une canalisation.';

  @override
  String analyzerHeuristic(String id, String version) {
    return 'Analyse d\'image sur l\'appareil · $id $version · scores heuristiques non calibrés';
  }

  @override
  String get runAnalysis => 'Lancer l\'analyse';

  @override
  String get analyzing => 'Analyse en cours…';

  @override
  String get noDetection =>
      'Aucun indice détecté automatiquement. Cela ne signifie pas l\'absence de réseau.';

  @override
  String saveHypotheses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enregistrer $count hypothèses',
      one: 'Enregistrer 1 hypothèse',
      zero: 'Aucune hypothèse sélectionnée',
    );
    return '$_temp0';
  }

  @override
  String get hypothesesSaved => 'Hypothèses enregistrées (statut : suspecté)';

  @override
  String alreadyAnalyzed(String id, String version) {
    return 'Cette photo a déjà été analysée avec $id $version.';
  }

  @override
  String get analysisUnsupported =>
      'Format d\'image non pris en charge par l\'analyse (ex. HEIC).';

  @override
  String get analysisTooSmall => 'Image trop petite pour être analysée.';

  @override
  String get addManualObservation => 'Ajouter une observation manuelle';

  @override
  String get drawBoxHint => 'Tracez un rectangle autour de l\'indice visible.';

  @override
  String get indicatorLabel => 'Type d\'indice';

  @override
  String get commentLabel => 'Commentaire';

  @override
  String get manualObservation => 'Observation manuelle';

  @override
  String get observationSaved => 'Observation enregistrée';

  @override
  String scoreLabel(int percent) {
    return 'Score $percent %';
  }

  @override
  String get recommendedAction => 'Action recommandée';

  @override
  String get savedObservations => 'Observations enregistrées';

  @override
  String get candidates => 'Résultats de l\'analyse (non enregistrés)';

  @override
  String get reviewPending => 'À examiner';

  @override
  String get reviewConfirmed => 'Indice visuel confirmé';

  @override
  String get reviewDismissed => 'Écarté';

  @override
  String get confirmVisual => 'Confirmer l\'indice';

  @override
  String get dismiss => 'Écarter';

  @override
  String get confirmVisualNote =>
      'Confirme l\'indice visible uniquement, pas la canalisation.';

  @override
  String get allIndicators => 'Tous les indices';

  @override
  String get noObservations => 'Aucune observation';

  @override
  String get noObservationsHint =>
      'Analysez les photos d\'une session pour proposer des hypothèses.';

  @override
  String get openPhoto => 'Voir la photo';

  @override
  String get analyzedAt => 'Analysé le';

  @override
  String get networkMapTitle => 'Carte réseau';

  @override
  String get networksListTitle => 'Réseaux';

  @override
  String get newNetwork => 'Nouveau réseau';

  @override
  String get editNetwork => 'Modifier le réseau';

  @override
  String get editRoute => 'Modifier le tracé';

  @override
  String get pipeIdLabel => 'Identifiant de la conduite';

  @override
  String get materialLabel => 'Matériau';

  @override
  String get materialOther => 'Autre';

  @override
  String get materialUnknown => 'Inconnu';

  @override
  String get diameterLabel => 'Diamètre';

  @override
  String get evidenceSection => 'Niveau de preuve';

  @override
  String get sourceTypeLabel => 'Source de l\'information';

  @override
  String get verificationStatusLabel => 'Statut de vérification';

  @override
  String get sourceAiHypothesis => 'Hypothèse IA';

  @override
  String get sourceVisualObservation => 'Observation visuelle';

  @override
  String get sourceEngineeringDrawing => 'Plan / documentation';

  @override
  String get sourceFieldVerification => 'Vérification terrain';

  @override
  String get sourceGprSurvey => 'Relevé GPR';

  @override
  String get knownDepthLabel => 'Profondeur connue';

  @override
  String get knownDepthHelp =>
      'Uniquement une valeur issue d\'un plan, d\'une mesure terrain ou d\'un relevé GPR.';

  @override
  String get depthNotAllowedHelp =>
      'Profondeur non saisissable : cette source ne permet pas de connaître la profondeur.';

  @override
  String get depthReferenceLabel => 'Référence de la profondeur';

  @override
  String get depthReferenceHint => 'N° de plan, rapport de fouille, relevé…';

  @override
  String get inspectorStatusNotice =>
      'En tant qu\'inspecteur, vous enregistrez des hypothèses. La confirmation est faite par la maintenance, le HSE ou un administrateur.';

  @override
  String get startPointLabel => 'Point de départ';

  @override
  String get startPointHint => 'Ex. : Vanne V12';

  @override
  String get endPointLabel => 'Point d\'arrivée';

  @override
  String get endPointHint => 'Ex. : Regard R3';

  @override
  String get attachedPhotos => 'Photos associées';

  @override
  String get createAndDrawRoute => 'Créer et tracer le parcours';

  @override
  String get modeLocal => 'Local (intérieur)';

  @override
  String get modeGps => 'GPS (extérieur)';

  @override
  String get layers => 'Calques';

  @override
  String get layerDrawing => 'Plan importé';

  @override
  String get layerReferences => 'Points de référence';

  @override
  String get layerRejected => 'Tracés rejetés';

  @override
  String get drawRouteHint =>
      'Touchez la carte pour ajouter les points du tracé (précision 0,1 m).';

  @override
  String get addReferenceHint =>
      'Touchez l\'emplacement du point de référence.';

  @override
  String get routeSaved => 'Tracé enregistré';

  @override
  String get saveRoute => 'Enregistrer le tracé';

  @override
  String routePoints(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point',
      zero: 'Aucun point',
    );
    return '$_temp0';
  }

  @override
  String get lengthLabel => 'Longueur';

  @override
  String get addMyPosition => 'Ajouter ma position GPS';

  @override
  String get newReferencePoint => 'Nouveau point de référence';

  @override
  String get referenceName => 'Nom';

  @override
  String get referenceNameHint => 'Ex. : Poteau C4';

  @override
  String get referenceSaved => 'Point de référence enregistré';

  @override
  String get importDrawing => 'Importer un plan';

  @override
  String get drawingName => 'Nom du plan';

  @override
  String get drawingNumber => 'N° de plan';

  @override
  String get drawingRevision => 'Indice / révision';

  @override
  String drawingNotCalibrated(String name) {
    return 'Plan « $name » non calé : il n\'est pas affiché.';
  }

  @override
  String get calibrate => 'Caler';

  @override
  String get calibrateDrawingTitle => 'Calage du plan';

  @override
  String get calibrationHelp =>
      'Touchez deux points éloignés du plan dont vous connaissez les coordonnées locales (ex. deux poteaux), puis saisissez ces coordonnées en mètres.';

  @override
  String calibrationPointN(int n) {
    return 'Point de calage $n';
  }

  @override
  String get calibrationPointHelp =>
      'Coordonnées locales réelles de ce point :';

  @override
  String calibrationResult(String pxPerMeter, String rotation) {
    return 'Échelle : $pxPerMeter px par mètre · rotation $rotation°';
  }

  @override
  String get calibrationSaved => 'Calage enregistré';

  @override
  String get valCalibrationTooClose =>
      'Les deux points de calage doivent être distants d\'au moins 1 m.';

  @override
  String get valCalibrationIdentical =>
      'Les deux points de calage sont identiques.';

  @override
  String get gpsMapUnavailableTitle => 'Carte GPS non configurée';

  @override
  String get gpsMapUnavailableBody =>
      'La carte extérieure utilise Google Maps et nécessite une clé d\'API propre à votre projet (voir docs/GOOGLE_MAPS_SETUP.md). Le mode local reste disponible.';

  @override
  String get startShort => 'Départ';

  @override
  String get endShort => 'Arrivée';

  @override
  String get add => 'Ajouter';

  @override
  String get depthUnknown => 'Profondeur : non documentée';

  @override
  String depthDocumented(String meters, String reference) {
    return 'Profondeur : $meters m (réf. $reference)';
  }

  @override
  String depthShort(String meters) {
    return 'prof. $meters m';
  }

  @override
  String get noRouteYet => 'Aucun tracé : utilisez « Modifier le tracé ».';

  @override
  String segmentN(int n) {
    return 'Tronçon $n';
  }

  @override
  String get inheritedFromNetwork => 'hérité du réseau';

  @override
  String get setEvidence => 'Preuve du tronçon';

  @override
  String get segmentSaved => 'Preuve du tronçon enregistrée';

  @override
  String detachedSegments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count tronçons documentés ne correspondent plus au tracé actuel.',
      one: '1 tronçon documenté ne correspond plus au tracé actuel.',
    );
    return '$_temp0';
  }

  @override
  String get noNetworks => 'Aucun réseau';

  @override
  String get valDepthRequiresSource =>
      'Une profondeur ne peut provenir que d\'un plan, d\'une vérification terrain ou d\'un relevé GPR.';

  @override
  String get valDepthReferenceRequired =>
      'Indiquez la référence de la profondeur (plan, rapport…).';

  @override
  String get valDepthOutOfRange => 'Profondeur invalide (0 à 50 m).';

  @override
  String get valAiCannotBeConfirmed =>
      'Une hypothèse IA ne peut pas être documentée ni vérifiée : changez la source.';

  @override
  String get valDiameterOutOfRange => 'Diamètre invalide.';

  @override
  String get valRouteNeeds2Points => 'Un tracé nécessite au moins 2 points.';

  @override
  String get invalidNumber => 'Nombre invalide';

  @override
  String get filterAllMasc => 'Tous';

  @override
  String get allMaterials => 'Tous les matériaux';

  @override
  String get hseTitle => 'Risques HSE';

  @override
  String get riskZonesTitle => 'Zones à risque';

  @override
  String get correctiveActionsTitle => 'Actions correctives';

  @override
  String get newZone => 'Nouvelle zone à risque';

  @override
  String get createZone => 'Créer la zone';

  @override
  String zoneCreated(String code) {
    return 'Zone $code créée';
  }

  @override
  String get zoneCode => 'Code de la zone';

  @override
  String get zoneName => 'Nom de la zone';

  @override
  String get zoneTypeLabel => 'Type de zone';

  @override
  String get riskLevelLabel => 'Niveau de risque';

  @override
  String get riskLow => 'Faible';

  @override
  String get riskMedium => 'Moyen';

  @override
  String get riskHigh => 'Élevé';

  @override
  String get riskCritical => 'Critique';

  @override
  String get zoneDrillingProhibited => 'Interdiction de perçage';

  @override
  String get zoneUndergroundUtility => 'Réseau enterré';

  @override
  String get zoneOpen => 'Active';

  @override
  String get zoneClosed => 'Levée';

  @override
  String get closeZone => 'Lever la zone';

  @override
  String get reopenZone => 'Réactiver la zone';

  @override
  String corridorBuffer(String meters) {
    return 'Corridor ±$meters m';
  }

  @override
  String corridorDescription(String meters) {
    return 'Corridor d\'interdiction de ±$meters m autour du tracé du réseau (tracé figé à la création de la zone).';
  }

  @override
  String polygonDescription(int count) {
    return 'Zone tracée sur la carte ($count sommets).';
  }

  @override
  String openActionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count actions en cours',
      one: '1 action en cours',
    );
    return '$_temp0';
  }

  @override
  String get createCorridor => 'Corridor d\'interdiction';

  @override
  String corridorDefaultName(String pipeId) {
    return 'Interdiction de perçage – $pipeId';
  }

  @override
  String get bufferLabel => 'Largeur de part et d\'autre';

  @override
  String get bufferHelp =>
      'Distance de sécurité de chaque côté du tracé (les tracés sont approximatifs).';

  @override
  String get valBufferOutOfRange => 'Largeur invalide (0 à 20 m).';

  @override
  String get valPolygonNeeds3Points => 'Une zone nécessite au moins 3 points.';

  @override
  String get drawZoneHint =>
      'Touchez la carte pour tracer le contour de la zone (3 points minimum).';

  @override
  String get layerZones => 'Zones à risque';

  @override
  String get checkDrillingPoint => 'Vérifier un point de perçage';

  @override
  String get drillCheckHint => 'Touchez l\'emplacement du perçage prévu.';

  @override
  String get drillPoint => 'Point de perçage';

  @override
  String networkAtDistance(String pipeId, String meters) {
    return '$pipeId à $meters m';
  }

  @override
  String get drillNothingRecordedTitle =>
      'Aucune zone ni réseau enregistré à moins de 2 m';

  @override
  String get drillNothingRecordedBody =>
      'Cela ne garantit pas l\'absence de réseau : les tracés de l\'application sont incomplets ou estimés. La vérification sur site et l\'autorisation de perçage restent obligatoires.';

  @override
  String get showClosedZones => 'Afficher les zones levées';

  @override
  String get noZones => 'Aucune zone à risque';

  @override
  String get noActions => 'Aucune action';

  @override
  String get newAction => 'Nouvelle action';

  @override
  String get actionTitleLabel => 'Action à réaliser';

  @override
  String get actionTitleHint => 'Ex. : Marquer la zone au sol';

  @override
  String get assignToMe => 'Je suis responsable de cette action';

  @override
  String get responsibleLabel => 'Responsable';

  @override
  String get deadlineLabel => 'Échéance';

  @override
  String get actionOpen => 'À faire';

  @override
  String get actionInProgress => 'En cours';

  @override
  String get actionDone => 'Réalisée';

  @override
  String get actionValidated => 'Validée';

  @override
  String get actionCancelled => 'Annulée';

  @override
  String get actionOverdue => 'En retard';

  @override
  String get actionsActive => 'À traiter';

  @override
  String get actionsCompleted => 'Terminées';

  @override
  String get startAction => 'Démarrer';

  @override
  String get markDone => 'Marquer réalisée';

  @override
  String get validateAction => 'Valider';

  @override
  String get reopen => 'Rouvrir';

  @override
  String get cancelAction => 'Annuler l\'action';

  @override
  String get inspectionComments => 'Commentaires d\'inspection';

  @override
  String get noComments => 'Aucun commentaire';

  @override
  String get addInspectionComment => 'Ajouter un commentaire d\'inspection';

  @override
  String get arDisclaimer =>
      'La réalité augmentée positionne des informations déjà enregistrées (tracés, zones). Elle ne détecte rien sous le béton ; la précision dépend de l\'alignement.';

  @override
  String get arUnavailableTitle => 'Réalité augmentée indisponible';

  @override
  String get arUnavailablePlatform =>
      'Cette version propose la réalité augmentée sur iPhone / iPad (ARKit). Sur Android, aucune extension ARCore maintenue n\'est encore compatible : utilisez la carte réseau 2D.';

  @override
  String get arUnavailableDevice =>
      'Cet appareil ne prend pas en charge le suivi ARKit.';

  @override
  String arWouldShow(int networks, int zones) {
    return 'Éléments affichables : $networks réseau(x) et $zones zone(s) à risque active(s).';
  }

  @override
  String get openNetworkMap => 'Ouvrir la carte réseau';

  @override
  String get arChooseReferences => 'Points d\'alignement';

  @override
  String get arChooseReferencesHelp =>
      'Choisissez au moins deux points de référence éloignés, accessibles au sol (poteaux, angles). Vous toucherez ensuite leur position réelle à l\'écran.';

  @override
  String get arNeedReferences =>
      'Ajoutez d\'abord au moins deux points de référence sur la carte réseau.';

  @override
  String get arStartAlignment => 'Démarrer l\'alignement';

  @override
  String arTapReference(String name) {
    return 'Touchez le sol au pied de « $name ».';
  }

  @override
  String get arTapMarker => 'Touchez le sol à l\'emplacement du repère.';

  @override
  String arAlignmentQuality(String cm, int count) {
    return 'Écart d\'alignement : $cm cm ($count points)';
  }

  @override
  String get arAlignmentPoor =>
      'Alignement imprécis : refaites-le avant de vous fier aux positions.';

  @override
  String get arPlaceMarker => 'Placer un repère';

  @override
  String get arRealign => 'Réaligner';

  @override
  String get arEstimated => 'Estimé (suspecté)';

  @override
  String get arRiskAreas => 'Zones à risque';

  @override
  String get markerFromAr => 'Repère placé en réalité augmentée';

  @override
  String get reportTitle => 'Rapport d\'inspection des réseaux enterrés';

  @override
  String get reportNone => 'Aucun élément.';

  @override
  String reportGenerated(String date) {
    return 'Généré le $date';
  }

  @override
  String get reportField => 'Rubrique';

  @override
  String get reportValue => 'Valeur';

  @override
  String get reportReference => 'Référence';

  @override
  String get reportDate => 'Date';

  @override
  String get reportPeriod => 'Période';

  @override
  String get reportDisclaimer =>
      'Ce rapport distingue les observations visuelles, les hypothèses générées par analyse d\'image, les informations issues de plans et les vérifications physiques. Les hypothèses et tracés estimés ne constituent pas une détection de canalisation sous le béton. Aucune profondeur n\'est indiquée sans source validée.';

  @override
  String get reportSummary => 'Synthèse';

  @override
  String get reportItem => 'Élément';

  @override
  String get reportCount => 'Nombre';

  @override
  String get reportMapNote =>
      'Carte en coordonnées locales du site (mètres). Couleurs : orange suspecté, bleu documenté, vert vérifié, gris rejeté ; rouge : zones à risque.';

  @override
  String get reportObservations => 'Observations visuelles et hypothèses';

  @override
  String get reportOrigin => 'Origine';

  @override
  String get reviewStatusLabel => 'Examen';

  @override
  String get reportAiNote =>
      'Scores d\'analyse automatique : heuristiques et non calibrés, ils classent des hypothèses et ne sont pas des probabilités.';

  @override
  String get reportStatus => 'Statut';

  @override
  String get reportPhotos => 'Photographies';

  @override
  String reportOtherMedia(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count autres médias (vidéos ou photos non reproduites), identifiés par leur empreinte :',
      one: '1 autre média (vidéo ou photo non reproduite), identifié par son empreinte :',
    );
    return '$_temp0';
  }

  @override
  String get reportSignatures => 'Signatures';

  @override
  String get reportSignName => 'Nom';

  @override
  String get reportSignature => 'Signature';

  @override
  String get reportsTitle => 'Rapports PDF';

  @override
  String get newReport => 'Nouveau rapport';

  @override
  String get generateReport => 'Générer le rapport';

  @override
  String get generatingReport => 'Génération du rapport…';

  @override
  String reportReady(String reference) {
    return 'Rapport $reference enregistré';
  }

  @override
  String get noReports => 'Aucun rapport';

  @override
  String get reportIncludePhotos => 'Inclure les photos';

  @override
  String get reportPeriodHelp =>
      'Les sessions de scan démarrées dans la période sont incluses. Réseaux, zones et actions : état actuel du site.';

  @override
  String get openReport => 'Ouvrir / partager';

  @override
  String get reportFingerprint => 'Empreinte SHA-256 du PDF';

  @override
  String get choosePeriod => 'Choisir la période';

  @override
  String reportPhotoLimit(int count) {
    return 'Au plus $count photos sont reproduites ; les autres sont listées avec leur empreinte.';
  }

  @override
  String get reportGridStep => 'Quadrillage :';

  @override
  String pendingUploads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count médias capturés n\'ont pas encore été envoyés.',
      one: '1 média capturé n\'a pas encore été envoyé.',
    );
    return '$_temp0';
  }

  @override
  String get sendNow => 'Envoyer maintenant';

  @override
  String pendingSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count médias envoyés',
      one: '1 média envoyé',
      zero: 'Aucun média envoyé (réseau indisponible ?)',
    );
    return '$_temp0';
  }
}
