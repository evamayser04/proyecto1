import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class LoginView extends StatelessWidget {

  final FirebaseAuth faInstance = FirebaseAuth.instance;
  final TextEditingController userController = new TextEditingController();
  final TextEditingController passwordController = new TextEditingController();

  Future<void> funClickGoogle(BuildContext context) async {
    try{
      if (kIsWeb) {
        await faInstance.signInWithPopup(GoogleAuthProvider());
      } else {
        final cuenta = await GoogleSignIn.instance.authenticate();
        final token = cuenta.authentication.idToken;
        final credencial = GoogleAuthProvider.credential(idToken: token);

        await faInstance.signInWithCredential(credencial);
      }

    Navigator.pushReplacementNamed(context, '/splashview');
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo iniciar sesión con Google')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: new AppBar(title: new Text("PROYECTO1 DAM2627")),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
        Text(
        "LOGIN",
        style: TextStyle(fontSize: 30, backgroundColor: Colors.red),
      ),
      TextField(
        controller: userController,
        decoration: InputDecoration(hintText: "Usuario"),
      ),
      TextField(
        obscureText: true,
        controller: passwordController,
        decoration: InputDecoration(hintText: "Contraseña"),
      ),
          TextButton(
            onPressed: () async{
              try {
                await faInstance.signInWithEmailAndPassword(
                  email: userController.text,
                  password: passwordController.text,
                );

                Navigator.pushReplacementNamed(context, '/homeview');
              } on FirebaseAuthException {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Correo o contraseña incorrectos')),
                );
                }
              },
            child: Text("Login"),
          ),
          TextButton(
            onPressed: () {
              funClickGoogle(context);
            },
            child: Text("Iniciar sesión con Google"),
          ),
          TextButton(
            onPressed: () {
              Navigator.pushNamed(context, '/registerview');
            },
            child: Text("Registrarse"),
          ),
        ]
      )
    );
  }
}