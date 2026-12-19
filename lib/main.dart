import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:proyecto1/MyApp.dart';
import 'firebase_options.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:proyecto1/insLib/NotificacionService.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  const usarEmuladores = bool.fromEnvironment('USAR_EMULADORES');

  if (usarEmuladores &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android)) {
    final host = kIsWeb ? '127.0.0.1' : '10.0.2.2';

    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
  }

  if (!kIsWeb) {
    await GoogleSignIn.instance.initialize();
  }
  if (kIsWeb || defaultTargetPlatform == TargetPlatform.android) {
    await NotificacionService.iniciar();
  }

  runApp(const MyApp());
}
