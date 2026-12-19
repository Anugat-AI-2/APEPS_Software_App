import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_config.dart';
import 'services/app_review_service.dart';
import 'services/app_update_service.dart';
import 'widgets/app_rating_dialog.dart';
import 'widgets/app_update_dialog.dart';

FirebaseAnalytics? get analytics {
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      return FirebaseAnalytics.instance;
    }
  } catch (_) {}
  return null;
}

final StreamController<String?> selectNotificationStream = StreamController<String?>.broadcast();

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  if (notificationResponse.payload != null) {
    selectNotificationStream.add(notificationResponse.payload);
  }
}

Future<String?> _downloadAndSaveFile(String url, String fileName) async {
  try {
    final Directory directory = await getApplicationDocumentsDirectory();
    final String filePath = '${directory.path}/$fileName';
    final http.Response response = await http.get(Uri.parse(url));
    final File file = File(filePath);
    await file.writeAsBytes(response.bodyBytes);
    return filePath;
  } catch (e) {
    debugPrint("Error downloading image: $e");
    return null;
  }
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!Platform.isAndroid && !Platform.isIOS) return;
  await Firebase.initializeApp();
  
  if (message.notification == null && message.data.isNotEmpty) {
    final String? title = message.data['title'];
    final String? body = message.data['body'] ?? message.data['message'];
    final String? link = message.data['link'] ?? message.data['url'];
    final String? imageUrl = message.data['image'];
    
    if (title != null || body != null) {
      const initializationSettings = InitializationSettings(android: AndroidInitializationSettings('@mipmap/launcher_icon'));
      await flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          if (response.payload != null) selectNotificationStream.add(response.payload);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      
      BigPictureStyleInformation? bigPictureStyleInformation;
      if (imageUrl != null && imageUrl.isNotEmpty) {
        final String? largeIconPath = await _downloadAndSaveFile(imageUrl, 'notification_image_${DateTime.now().millisecondsSinceEpoch}.jpg');
        if (largeIconPath != null) {
          bigPictureStyleInformation = BigPictureStyleInformation(
            FilePathAndroidBitmap(largeIconPath),
            hideExpandedLargeIcon: true,
            contentTitle: title,
            summaryText: body,
          );
        }
      }
      
      await flutterLocalNotificationsPlugin.show(
        message.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'high_importance_channel',
            'High Importance Notifications',
            icon: '@drawable/ic_notification',
            largeIcon: const DrawableResourceAndroidBitmap('ic_notification_large'),
            color: const Color(0xFFF8D770),
            importance: Importance.max,
            priority: Priority.high,
            styleInformation: bigPictureStyleInformation,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: link,
      );
    }
  }
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      const initializationSettings = InitializationSettings(android: AndroidInitializationSettings('@mipmap/launcher_icon'));
      await flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          if (response.payload != null) selectNotificationStream.add(response.payload);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      
      if (Platform.isAndroid) {
        await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(const AndroidNotificationChannel(
              'high_importance_channel',
              'High Importance Notifications',
              importance: Importance.max,
            ));
      }
    } catch (e) {
      debugPrint("Firebase initialization error: $e");
    }

    // Set status bar style for better visibility on dark backgrounds
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light, // White icons for dark theme
      statusBarBrightness: Brightness.dark,      // For iOS
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'APEPS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF673AB7)),
        useMaterial3: true,
      ),
      home: const WebViewPage(),
    );
  }
}

class WebViewPage extends StatefulWidget {
  const WebViewPage({super.key});
  @override
  State<WebViewPage> createState() => _WebViewPageState();
}

class _WebViewPageState extends State<WebViewPage> with WidgetsBindingObserver {
  static const MethodChannel _locationChannel = MethodChannel('com.hiralal.apeps/location');
  static const Duration _locationPromptCooldown = Duration(seconds: 2);

  InAppWebViewController? webViewController;
  PullToRefreshController? pullToRefreshController;
  double progress = 0;
  String? fcmToken;
  bool isConnected = true;
  late StreamSubscription<List<ConnectivityResult>> connectivitySubscription;
  Future<void>? _startupPermissionsFuture;
  Future<Map<String, dynamic>>? _activeLocationCheck;
  Completer<void>? _resumeCompleter;
  bool _sawAppPauseForSettings = false;
  DateTime? _lastLocationPromptDismissedAt;

  final String initialUrl = AppConfig.webUrl;
  String? pendingNotificationUrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    debugPrint("🌐 [AppConfig] Active Web URL: ${AppConfig.webUrl} (Local dev: ${AppConfig.useLocalUrl})");
    _checkConnectivity();
    _startupPermissionsFuture = _requestPermissions();
    _setupFCM();
    _handleInitialMessage();
    _initPullToRefresh();
    
    connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      setState(() {
        isConnected = results.isNotEmpty && results.first != ConnectivityResult.none;
      });
      if (isConnected) webViewController?.reload();
    });

    selectNotificationStream.stream.listen((String? payload) {
      if (payload != null && payload.isNotEmpty) {
        analytics?.logEvent(
          name: 'notification_open',
          parameters: {'link': payload},
        );
        _handleLink(payload);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForAppUpdate();
      _setupFCM();
    });
  }

  void _showUpdateDialogIfMounted() {
    if (mounted) {
      AppUpdateDialog.show(context);
    }
  }

  void _showRatingDialogIfMounted() {
    if (mounted) {
      AppRatingDialog.show(context);
    }
  }

  Future<void> _checkForAppUpdate() async {
    final result = await AppUpdateService.checkForUpdate();
    if (result.status == CustomUpdateStatus.updateAvailable) {
      _showUpdateDialogIfMounted();
    }
  }

  Future<void> _handleInitialMessage() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _handleFCMMessage(initialMessage);
      }
    } catch (_) {}
  }

  void _handleFCMMessage(RemoteMessage message) {
    analytics?.logEvent(
      name: 'notification_open',
      parameters: {
        'message_id': message.messageId ?? '',
        'title': message.notification?.title ?? message.data['title'] ?? '',
      },
    );
    final String? link = message.data['link'] ?? message.data['url'];
    if (link != null && link.isNotEmpty) {
      _handleLink(link);
    }
  }

  void _handleLink(String link) {
    if (link.trim().isEmpty) return;
    debugPrint("🔗 [Notification] Received link to navigate: $link");

    String targetUrl = link.trim();
    if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
      final String cleanPath = targetUrl.startsWith('/') ? targetUrl : '/$targetUrl';
      targetUrl = '${AppConfig.webUrl}$cleanPath';
    }

    debugPrint("🌐 [Notification] Navigating webview to: $targetUrl");
    if (webViewController != null) {
      webViewController?.loadUrl(urlRequest: URLRequest(url: WebUri(targetUrl)));
    } else {
      pendingNotificationUrl = targetUrl;
    }
  }

  void _initPullToRefresh() {
    pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(
        color: const Color(0xFF0B0B0C),
        backgroundColor: const Color(0xFFFFFFFF),
      ),
      onRefresh: () async {
        if (Platform.isAndroid) {
          webViewController?.reload();
        } else if (Platform.isIOS) {
          webViewController?.loadUrl(urlRequest: URLRequest(url: await webViewController?.getUrl()));
        }
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final completer = _resumeCompleter;
    _resumeCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    connectivitySubscription.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_resumeCompleter == null) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _sawAppPauseForSettings = true;
    } else if (state == AppLifecycleState.resumed && _sawAppPauseForSettings) {
      _sawAppPauseForSettings = false;
      final completer = _resumeCompleter;
      _resumeCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
    }
  }

  Future<void> _checkConnectivity() async {
    final List<ConnectivityResult> results = await Connectivity().checkConnectivity();
    setState(() {
      isConnected = results.isNotEmpty && results.first != ConnectivityResult.none;
    });
  }

  Future<void> _setupFCM() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedToken = prefs.getString('fcm_token');
      if (cachedToken != null && cachedToken.isNotEmpty) {
        fcmToken = cachedToken;
        debugPrint("📱 [FCM] Loaded cached token from local storage: $fcmToken");
        _syncFCMToken();
      }

      if (Platform.isAndroid) {
        await Permission.notification.request();
      }

      FirebaseMessaging messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      debugPrint("📱 [FCM] Notification authorization status: ${settings.authorizationStatus}");

      // Ensure old token from previous Firebase project is purged for master-diorama-509314-f8
      const projectMigratedKey = 'fcm_project_migrated_v3';
      if (prefs.getBool(projectMigratedKey) != true) {
        try {
          await messaging.deleteToken();
          await prefs.remove('fcm_token');
          await prefs.setBool(projectMigratedKey, true);
          debugPrint("🧹 [FCM] Cleared previous token for new Firebase project");
        } catch (e) {
          debugPrint("FCM reset error: $e");
        }
      }

      // Always fetch the live FCM token
      final liveToken = await messaging.getToken();
      if (liveToken != null && liveToken.isNotEmpty) {
        fcmToken = liveToken;
        await prefs.setString('fcm_token', liveToken);
        debugPrint("📱 [FCM] Native Token: $fcmToken");
        _syncFCMToken();
      }

      // Listen for live token refreshes from Firebase / Play Services
      messaging.onTokenRefresh.listen((String newToken) async {
        fcmToken = newToken;
        await prefs.setString('fcm_token', newToken);
        debugPrint("🔄 [FCM] Token Refreshed: $newToken");
        _syncFCMToken();
      });
      
      // Subscribe to global and mobile topics for broadcast notifications
      await messaging.subscribeToTopic('all_users');
      await messaging.subscribeToTopic('mobile_users');
      debugPrint("Subscribed to global notifications topics: all_users, mobile_users");

        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          _handleFCMMessage(message);
        });

        FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
          final String? title = message.notification?.title ?? message.data['title'];
          final String? body = message.notification?.body ?? message.data['body'] ?? message.data['message'];
          final String? link = message.data['link'] ?? message.data['url'];
          final String? imageUrl = message.notification?.android?.imageUrl ?? message.notification?.apple?.imageUrl ?? message.data['image'] ?? message.data['imageUrl'];
          
          // When app is in foreground and this is a group chat message,
          // the WebView already handles the real-time chat sync and sound.
          // Skip showing a duplicate local notification banner over the user's screen.
          if (message.data['type'] == 'group_chat') {
            return;
          }
          
          if (title != null || body != null) {
            BigPictureStyleInformation? bigPictureStyleInformation;
            if (imageUrl != null && imageUrl.isNotEmpty) {
              final String? largeIconPath = await _downloadAndSaveFile(imageUrl, 'notification_image_${DateTime.now().millisecondsSinceEpoch}.jpg');
              if (largeIconPath != null) {
                bigPictureStyleInformation = BigPictureStyleInformation(
                  FilePathAndroidBitmap(largeIconPath),
                  hideExpandedLargeIcon: true,
                  contentTitle: title,
                  summaryText: body,
                );
              }
            }
            
            flutterLocalNotificationsPlugin.show(
              message.hashCode,
              title,
              body,
              NotificationDetails(
                android: AndroidNotificationDetails(
                  'high_importance_channel',
                  'High Importance Notifications',
                  icon: '@drawable/ic_notification',
                  largeIcon: const DrawableResourceAndroidBitmap('ic_notification_large'),
                  color: const Color(0xFFF8D770),
                  importance: Importance.max,
                  priority: Priority.high,
                  styleInformation: bigPictureStyleInformation,
                ),
                iOS: const DarwinNotificationDetails(
                  presentAlert: true,
                  presentBadge: true,
                  presentSound: true,
                ),
              ),
              payload: link,
            );
          }
        });
    } catch (e) {
      debugPrint("FCM error: $e");
    }
  }

  Future<void> _requestPermissions() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        await [
          Permission.camera,
          Permission.microphone,
          Permission.notification,
          Permission.locationWhenInUse,
        ].request();
      } catch (e) {
        debugPrint("Startup permission request error: $e");
      }
    }
  }

  bool _isInLocationPromptCooldown() {
    final lastDismissed = _lastLocationPromptDismissedAt;
    if (lastDismissed == null) return false;
    return DateTime.now().difference(lastDismissed) < _locationPromptCooldown;
  }

  void _markLocationPromptDismissed() {
    _lastLocationPromptDismissedAt = DateTime.now();
  }

  Future<bool> _openLocationSettings() async {
    if (Platform.isAndroid) {
      try {
        final bool? opened = await _locationChannel.invokeMethod<bool>('openLocationSettings');
        if (opened == true) return true;
      } catch (e) {
        debugPrint("Error opening location settings: $e");
      }
    }
    return await openAppSettings();
  }

  Future<void> _openSettingsAndWaitForResume(Future<bool> Function() openAction) async {
    final completer = Completer<void>();
    _resumeCompleter = completer;
    _sawAppPauseForSettings = false;
    bool opened = false;
    try {
      opened = await openAction();
    } catch (e) {
      debugPrint("Error opening settings: $e");
      opened = false;
    }
    if (!opened) {
      if (identical(_resumeCompleter, completer)) {
        _resumeCompleter = null;
        _sawAppPauseForSettings = false;
      }
      return;
    }
    await completer.future.timeout(
      const Duration(seconds: 120),
      onTimeout: () {},
    );
    if (identical(_resumeCompleter, completer)) {
      _resumeCompleter = null;
      _sawAppPauseForSettings = false;
    }
  }

  Future<Map<String, dynamic>> _ensureLocationReady() {
    final activeCheck = _activeLocationCheck;
    if (activeCheck != null) return activeCheck;
    final check = _runLocationCheck();
    _activeLocationCheck = check;
    check.whenComplete(() {
      if (identical(_activeLocationCheck, check)) {
        _activeLocationCheck = null;
      }
    });
    return check;
  }

  Future<Map<String, dynamic>> _runLocationCheck() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return {
        'ready': true,
        'granted': true,
        'serviceEnabled': true,
        'permanentlyDenied': false,
      };
    }

    final startupFuture = _startupPermissionsFuture;
    if (startupFuture != null) {
      try {
        await startupFuture;
      } catch (_) {}
    }

    PermissionStatus status = await Permission.locationWhenInUse.status;
    bool isGranted = status.isGranted || status.isLimited;

    if (!isGranted) {
      if (_isInLocationPromptCooldown()) {
        return {
          'ready': false,
          'granted': false,
          'serviceEnabled': false,
          'permanentlyDenied': status.isPermanentlyDenied,
        };
      }

      if (!status.isPermanentlyDenied) {
        try {
          status = await Permission.locationWhenInUse.request();
        } catch (e) {
          debugPrint("Location permission request error: $e");
          status = await Permission.locationWhenInUse.status;
        }
        isGranted = status.isGranted || status.isLimited;
      }

      if (!isGranted) {
        if (status.isPermanentlyDenied && mounted) {
          final bool? shouldOpenSettings = await _showLocationPermissionPrompt();
          if (shouldOpenSettings == true) {
            await _openSettingsAndWaitForResume(openAppSettings);
            status = await Permission.locationWhenInUse.status;
            isGranted = status.isGranted || status.isLimited;
          }
        }
        if (!isGranted) {
          _markLocationPromptDismissed();
          return {
            'ready': false,
            'granted': false,
            'serviceEnabled': false,
            'permanentlyDenied': status.isPermanentlyDenied,
          };
        }
      }
    }

    ServiceStatus serviceStatus;
    try {
      serviceStatus = await Permission.locationWhenInUse.serviceStatus;
    } catch (e) {
      debugPrint("Location service status check error: $e");
      serviceStatus = ServiceStatus.enabled;
    }

    if (serviceStatus == ServiceStatus.disabled) {
      if (!_isInLocationPromptCooldown() && mounted) {
        final bool? shouldTurnOn = await _showLocationServicePrompt();
        if (shouldTurnOn == true && Platform.isAndroid) {
          await _openSettingsAndWaitForResume(_openLocationSettings);
          try {
            serviceStatus = await Permission.locationWhenInUse.serviceStatus;
          } catch (_) {
            serviceStatus = ServiceStatus.enabled;
          }
        }
      }

      if (serviceStatus == ServiceStatus.disabled) {
        _markLocationPromptDismissed();
        return {
          'ready': false,
          'granted': true,
          'serviceEnabled': false,
          'permanentlyDenied': false,
        };
      }
    }

    return {
      'ready': true,
      'granted': true,
      'serviceEnabled': true,
      'permanentlyDenied': false,
    };
  }

  Future<bool?> _showLocationPermissionPrompt() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Location Permission Needed"),
        content: const Text(
          "Location access is blocked for APEPS. Please enable precise location in Settings to continue.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Open Settings"),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showLocationServicePrompt() {
    final bool isAndroid = Platform.isAndroid;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Turn On Location"),
        content: Text(
          isAndroid
              ? "Your device's location (GPS) is turned off. Please turn it on to continue."
              : "Location Services are turned off. Please turn them on in Settings > Privacy & Security > Location Services to continue.",
        ),
        actions: isAndroid
            ? [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text("Cancel"),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text("Turn On Location"),
                ),
              ]
            : [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text("OK"),
                ),
              ],
      ),
    );
  }

  // Google blocks its OAuth consent screen inside embedded WebViews, so the
  // web page's normal signInWithPopup can't work here. Instead the page calls
  // this native handler, which uses Android's real account picker and hands
  // back a Firebase ID token the web page can send to the backend exactly
  // like it does after a successful web popup login.
  Future<Map<String, dynamic>> _handleNativeGoogleSignIn() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      final GoogleSignInAccount? account = await googleSignIn.signIn();
      if (account == null) {
        return {'success': false, 'error': 'cancelled'};
      }
      final GoogleSignInAuthentication googleAuth = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
      final idToken = await userCredential.user?.getIdToken();
      if (idToken == null) {
        return {'success': false, 'error': 'no_id_token'};
      }
      return {'success': true, 'idToken': idToken};
    } catch (e) {
      debugPrint("Native Google Sign-In error: $e");
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<PermissionResponse> _handleWebViewPermissionRequest(PermissionRequest request) async {
    final List<PermissionResourceType> grantedResources = [];
    bool anyPermanentlyDenied = false;

    for (final resource in request.resources) {
      Permission? nativePermission;
      if (resource == PermissionResourceType.CAMERA) {
        nativePermission = Permission.camera;
      } else if (resource == PermissionResourceType.MICROPHONE) {
        nativePermission = Permission.microphone;
      }

      if (nativePermission == null) {
        // Resource we don't gate natively (e.g. protected media id); allow it.
        grantedResources.add(resource);
        continue;
      }

      PermissionStatus status = await nativePermission.status;
      if (!status.isGranted && !status.isPermanentlyDenied) {
        status = await nativePermission.request();
      }
      if (status.isGranted) {
        grantedResources.add(resource);
      } else if (status.isPermanentlyDenied) {
        anyPermanentlyDenied = true;
      }
    }

    if (anyPermanentlyDenied && mounted) {
      _showPermissionSettingsPrompt();
    }

    return PermissionResponse(
      resources: grantedResources,
      action: grantedResources.length == request.resources.length
          ? PermissionResponseAction.GRANT
          : PermissionResponseAction.DENY,
    );
  }

  void _showPermissionSettingsPrompt() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Permission Needed"),
        content: const Text(
          "Camera or microphone access is blocked for this app. Please enable it from Settings to record.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text("Open Settings"),
          ),
        ],
      ),
    );
  }

  bool _isSpecialInlineScheme(String scheme) {
    return scheme == 'about' ||
        scheme == 'data' ||
        scheme == 'blob' ||
        scheme == 'javascript';
  }

  bool _isDownloadUrl(Uri uri) {
    final path = uri.path.toLowerCase();
    const downloadExtensions = [
      '.pdf',
      '.doc',
      '.docx',
      '.xls',
      '.xlsx',
      '.csv',
      '.ppt',
      '.pptx',
      '.zip',
    ];
    if (downloadExtensions.any(path.endsWith)) {
      return true;
    }
    for (final entry in uri.queryParameters.entries) {
      final key = entry.key.toLowerCase();
      final value = entry.value.toLowerCase();
      if (key == 'response-content-disposition' && value.contains('attachment')) {
        return true;
      }
      if (key == 'download' && (value == '1' || value == 'true')) {
        return true;
      }
    }
    return false;
  }

  bool _shouldOpenExternally(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (_isSpecialInlineScheme(scheme)) return false;
    if (scheme != 'http' && scheme != 'https') return true;
    if (uri.toString().contains('external_pay=true')) return true;
    if (_isDownloadUrl(uri)) return true;
    return !AppConfig.isAppDomain(uri.toString());
  }

  Future<bool> _openExternalUrl(Uri rawUri) async {
    final raw = rawUri.toString().trim();
    if (raw.isEmpty) return false;
    final uri = rawUri.hasScheme
        ? rawUri
        : Uri.parse('${AppConfig.webUrl}${raw.startsWith('/') ? raw : '/$raw'}');

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched) return true;
    } catch (e) {
      debugPrint("External launch error for $uri: $e");
    }

    if (uri.scheme.toLowerCase() == 'intent') {
      final match = RegExp(r'S\.browser_fallback_url=([^;]+)').firstMatch(raw);
      if (match != null) {
        final fallback = Uri.tryParse(Uri.decodeComponent(match.group(1)!));
        if (fallback != null) {
          try {
            if (await launchUrl(fallback, mode: LaunchMode.externalApplication)) {
              return true;
            }
          } catch (_) {}
        }
      }
    }

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (launched) return true;
    } catch (e) {
      debugPrint("Fallback launch error for $uri: $e");
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Could not open link.")),
      );
    }
    return false;
  }

  Future<void> _handleOpenUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) return;
    final uri = parsed.hasScheme
        ? parsed
        : Uri.tryParse('${AppConfig.webUrl}${trimmed.startsWith('/') ? trimmed : '/$trimmed'}');
    if (uri == null) return;
    if (_isSpecialInlineScheme(uri.scheme.toLowerCase())) return;

    if (_shouldOpenExternally(uri)) {
      await _openExternalUrl(uri);
    } else {
      webViewController?.loadUrl(urlRequest: URLRequest(url: WebUri(uri.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await webViewController?.canGoBack() ?? false) {
          webViewController?.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(initialUrl)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  useShouldOverrideUrlLoading: true,
                  useOnDownloadStart: true,
                  allowFileAccessFromFileURLs: true,
                  allowUniversalAccessFromFileURLs: true,
                  allowFileAccess: true,
                  allowContentAccess: true,
                  mediaPlaybackRequiresUserGesture: false,
                  allowsInlineMediaPlayback: true,
                  geolocationEnabled: true,
                  useOnLoadResource: true,
                  userAgent: "Mozilla/5.0 (Linux; Android 10; APEPS_APP_WRAPPER) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Mobile Safari/537.36",
                  transparentBackground: true,
                  supportMultipleWindows: true,
                  allowsBackForwardNavigationGestures: true,
                  overScrollMode: OverScrollMode.ALWAYS,
                  isInspectable: true,
                ),
                pullToRefreshController: pullToRefreshController,
                shouldOverrideUrlLoading: (controller, navigationAction) async {
                  if (!navigationAction.isForMainFrame) {
                    return NavigationActionPolicy.ALLOW;
                  }
                  final webUri = navigationAction.request.url;
                  if (webUri == null) return NavigationActionPolicy.ALLOW;
                  final uri = Uri.tryParse(webUri.toString());
                  if (uri == null) return NavigationActionPolicy.ALLOW;
                  if (_shouldOpenExternally(uri)) {
                    debugPrint("🔗 External link detected, launching externally: $uri");
                    await _openExternalUrl(uri);
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
                onDownloadStartRequest: (controller, downloadStartRequest) async {
                  final uri = Uri.tryParse(downloadStartRequest.url.toString());
                  if (uri != null) {
                    debugPrint("⬇️ Download detected, opening externally: $uri");
                    await _openExternalUrl(uri);
                  }
                },
                onWebViewCreated: (controller) {
                  webViewController = controller;
                  controller.addJavaScriptHandler(
                    handlerName: 'nativeGoogleSignIn',
                    callback: (args) async {
                      return await _handleNativeGoogleSignIn();
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'getNativeFCMToken',
                    callback: (args) {
                      return fcmToken;
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'notifyUserLoggedIn',
                    callback: (args) async {
                      try {
                        final prefs = await SharedPreferences.getInstance();
                        if (args.isNotEmpty && args.first is Map) {
                          final data = args.first as Map;
                          final userId = data['userId']?.toString();
                          final email = data['email']?.toString();
                          if (userId != null) await prefs.setString('logged_in_user_id', userId);
                          if (email != null) await prefs.setString('logged_in_email', email);
                          debugPrint("📱 [Native Wrapper] User logged in sync: $email ($userId)");
                        }
                      } catch (e) {
                        debugPrint("Error handling notifyUserLoggedIn: $e");
                      }
                      return {'success': true, 'fcmToken': fcmToken};
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'requestAppRating',
                    callback: (args) async {
                      _showRatingDialogIfMounted();
                      return {'success': true};
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'openPlayStoreRating',
                    callback: (args) async {
                      return await AppReviewService.openStoreListing();
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'checkAppUpdate',
                    callback: (args) async {
                      final result = await AppUpdateService.checkForUpdate();
                      final isAvailable = result.status == CustomUpdateStatus.updateAvailable;
                      if (isAvailable) {
                        _showUpdateDialogIfMounted();
                      }
                      return {
                        'updateAvailable': isAvailable,
                        'status': result.status.toString(),
                      };
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'triggerAppUpdate',
                    callback: (args) async {
                      _showUpdateDialogIfMounted();
                      return {'success': true};
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'ensureLocationReady',
                    callback: (args) async {
                      return await _ensureLocationReady();
                    },
                  );
                  controller.addJavaScriptHandler(
                    handlerName: 'openUrl',
                    callback: (args) async {
                      final rawUrl = args.isNotEmpty ? args.first?.toString() ?? '' : '';
                      await _handleOpenUrl(rawUrl);
                      return {'success': true};
                    },
                  );
                },
                onLoadStart: (controller, url) {
                  setState(() {
                    progress = 0;
                  });
                },
                onLoadStop: (controller, url) async {
                  pullToRefreshController?.endRefreshing();
                  if (Platform.isAndroid) {
                    pullToRefreshController?.setEnabled(true);
                  }
                  setState(() {
                    progress = 1.0;
                  });
                  _syncFCMToken();
                  if (pendingNotificationUrl != null) {
                    final String navUrl = pendingNotificationUrl!;
                    pendingNotificationUrl = null;
                    debugPrint("🚀 [Notification] Loading pending notification URL: $navUrl");
                    controller.loadUrl(urlRequest: URLRequest(url: WebUri(navUrl)));
                  }
                },
                onUpdateVisitedHistory: (controller, url, isReload) {
                  if (Platform.isAndroid) {
                    pullToRefreshController?.setEnabled(true);
                  }
                },
                onProgressChanged: (controller, p) {
                  if (p == 100) {
                    pullToRefreshController?.endRefreshing();
                  }
                  setState(() {
                    progress = p / 100;
                  });
                },
                onCreateWindow: (controller, createWindowAction) async {
                  final rawUrl = createWindowAction.request.url?.toString();
                  if (rawUrl != null && rawUrl.isNotEmpty && rawUrl != 'about:blank') {
                    await _handleOpenUrl(rawUrl);
                    return false;
                  }
                  _showPopupDialog(windowId: createWindowAction.windowId);
                  return true;
                },
                onScrollChanged: (controller, x, y) {
                  if (Platform.isAndroid) {
                    pullToRefreshController?.setEnabled(y <= 2);
                  }
                },
                onPermissionRequest: (controller, request) async {
                  return await _handleWebViewPermissionRequest(request);
                },
                onGeolocationPermissionsShowPrompt: (controller, origin) async {
                  final result = await _ensureLocationReady();
                  return GeolocationPermissionShowPromptResponse(
                    origin: origin,
                    allow: result['ready'] == true,
                    retain: false,
                  );
                },
              ),
              
              // Browser-style thin progress bar at the top
              if (progress < 1.0)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SizedBox(
                    height: 2.5,
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.transparent,
                      color: const Color(0xFF673AB7),
                      minHeight: 2.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPopupDialog({WebUri? url, int? windowId}) {
    bool isClosed = false;
    WebUri? currentUrl = url;

    void closeSheet(BuildContext sheetContext) {
      if (!isClosed && Navigator.of(sheetContext).canPop()) {
        isClosed = true;
        Navigator.of(sheetContext).pop();
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.9,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.black87),
                    onPressed: () => closeSheet(sheetContext),
                    tooltip: 'Close',
                  ),
                  const Expanded(
                    child: Text(
                      'Opening Link',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black87),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.open_in_browser, color: Colors.black87),
                    onPressed: () async {
                      final target = currentUrl?.toString();
                      if (target != null && target.isNotEmpty && target != 'about:blank') {
                        final uri = Uri.tryParse(target);
                        if (uri != null) {
                          closeSheet(sheetContext);
                          await _openExternalUrl(uri);
                        }
                      }
                    },
                    tooltip: 'Open in Browser',
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: Colors.white,
                child: InAppWebView(
                  windowId: windowId,
                  initialUrlRequest: url != null ? URLRequest(url: url) : null,
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    useShouldOverrideUrlLoading: true,
                    useOnDownloadStart: true,
                    userAgent: "Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Mobile Safari/537.36",
                  ),
                  shouldOverrideUrlLoading: (controller, navigationAction) async {
                    if (!navigationAction.isForMainFrame) {
                      return NavigationActionPolicy.ALLOW;
                    }
                    final navUrl = navigationAction.request.url;
                    if (navUrl == null) return NavigationActionPolicy.ALLOW;
                    final uri = Uri.tryParse(navUrl.toString());
                    if (uri == null || _isSpecialInlineScheme(uri.scheme.toLowerCase())) {
                      return NavigationActionPolicy.ALLOW;
                    }
                    currentUrl = navUrl;
                    if (_shouldOpenExternally(uri)) {
                      closeSheet(sheetContext);
                      await _openExternalUrl(uri);
                      return NavigationActionPolicy.CANCEL;
                    }
                    closeSheet(sheetContext);
                    webViewController?.loadUrl(urlRequest: URLRequest(url: navUrl));
                    return NavigationActionPolicy.CANCEL;
                  },
                  onDownloadStartRequest: (controller, downloadStartRequest) async {
                    final uri = Uri.tryParse(downloadStartRequest.url.toString());
                    if (uri != null) {
                      closeSheet(sheetContext);
                      await _openExternalUrl(uri);
                    }
                  },
                  onLoadStop: (controller, loadedUrl) async {
                    if (loadedUrl == null) return;
                    currentUrl = loadedUrl;
                    final uri = Uri.tryParse(loadedUrl.toString());
                    if (uri == null || _isSpecialInlineScheme(uri.scheme.toLowerCase())) {
                      return;
                    }
                    if (_shouldOpenExternally(uri)) {
                      closeSheet(sheetContext);
                      await _openExternalUrl(uri);
                    } else if (AppConfig.isAppDomain(loadedUrl.toString())) {
                      closeSheet(sheetContext);
                      webViewController?.loadUrl(urlRequest: URLRequest(url: loadedUrl));
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _syncFCMToken() async {
    if (webViewController != null) {
      debugPrint("📡 [FCM/Bridge] Syncing native app bridge to webview...");
      await webViewController?.evaluateJavascript(
        source: """
          try {
            if ('$fcmToken' !== 'null' && '$fcmToken' !== '') {
              localStorage.setItem('apeps_flutter_fcm_token', '$fcmToken');
            }
            localStorage.setItem('is_flutter_wrapper', 'true');
            if (typeof window.registerFlutterFCMToken === 'function' && '$fcmToken' !== 'null') {
              window.registerFlutterFCMToken('$fcmToken');
            }
            window.requestAppRating = function() {
              if (window.flutter_inappwebview) {
                return window.flutter_inappwebview.callHandler('requestAppRating');
              }
            };
            window.checkAppUpdate = function() {
              if (window.flutter_inappwebview) {
                return window.flutter_inappwebview.callHandler('checkAppUpdate');
              }
            };
            if (navigator.mediaDevices) {
              navigator.mediaDevices.getDisplayMedia = function() {
                return Promise.reject(new DOMException("Screen recording is disabled for privacy and security.", "NotAllowedError"));
              };
            }
            if (!window.__apepsWindowOpenWrapped) {
              window.__apepsWindowOpenWrapped = true;
              const origWindowOpen = window.open.bind(window);
              window.open = function(url, target, features) {
                const rawUrl = url == null ? '' : String(url).trim();
                const isNewTab = !target || target === '_blank';
                if (isNewTab && rawUrl && rawUrl !== 'about:blank') {
                  try {
                    const resolved = new URL(rawUrl, window.location.href).href;
                    if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
                      window.flutter_inappwebview.callHandler('openUrl', resolved);
                      return null;
                    }
                  } catch (e) {}
                }
                return origWindowOpen(url, target, features);
              };
            }
            if (navigator.geolocation && !window.__apepsGeolocationWrapped) {
              window.__apepsGeolocationWrapped = true;
              const origGetCurrentPosition = navigator.geolocation.getCurrentPosition.bind(navigator.geolocation);
              const origWatchPosition = navigator.geolocation.watchPosition.bind(navigator.geolocation);
              const origClearWatch = navigator.geolocation.clearWatch.bind(navigator.geolocation);
              let nextWatchId = 100000;
              const pendingWatches = new Map();

              const buildGeoError = function(res) {
                const denied = res && !res.granted;
                return {
                  code: denied ? 1 : 2,
                  message: denied ? 'Location permission is required.' : 'Location is turned off on your device.',
                  PERMISSION_DENIED: 1,
                  POSITION_UNAVAILABLE: 2,
                  TIMEOUT: 3,
                };
              };

              const checkNativeLocation = function() {
                if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
                  return window.flutter_inappwebview.callHandler('ensureLocationReady');
                }
                return Promise.resolve({ ready: true, granted: true, serviceEnabled: true });
              };

              navigator.geolocation.getCurrentPosition = function(success, error, options) {
                checkNativeLocation().then(function(res) {
                  if (res && res.ready) {
                    origGetCurrentPosition(success, error, options);
                  } else if (typeof error === 'function') {
                    error(buildGeoError(res));
                  }
                }).catch(function() {
                  origGetCurrentPosition(success, error, options);
                });
              };

              navigator.geolocation.watchPosition = function(success, error, options) {
                const fakeId = nextWatchId++;
                const entry = { cancelled: false, realId: null };
                pendingWatches.set(fakeId, entry);
                checkNativeLocation().then(function(res) {
                  if (entry.cancelled) return;
                  if (res && res.ready) {
                    entry.realId = origWatchPosition(success, error, options);
                  } else {
                    pendingWatches.delete(fakeId);
                    if (typeof error === 'function') {
                      error(buildGeoError(res));
                    }
                  }
                }).catch(function() {
                  if (!entry.cancelled) {
                    entry.realId = origWatchPosition(success, error, options);
                  }
                });
                return fakeId;
              };

              navigator.geolocation.clearWatch = function(id) {
                const entry = pendingWatches.get(id);
                if (entry) {
                  entry.cancelled = true;
                  if (entry.realId !== null) {
                    origClearWatch(entry.realId);
                  }
                  pendingWatches.delete(id);
                  return;
                }
                origClearWatch(id);
              };
            }
          } catch(e) { console.error('App bridge error:', e); }
        """,
      );
    }
  }
}
