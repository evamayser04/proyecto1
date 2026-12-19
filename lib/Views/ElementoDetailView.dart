import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:proyecto1/FbObjects/Elemento.dart';
import 'package:proyecto1/Views/ElementoFormView.dart';
import 'package:proyecto1/Widgets/TiempoWidget.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:url_launcher/url_launcher.dart';

class ElementoDetailView extends StatefulWidget {
  const ElementoDetailView({super.key, required this.elemento});
  final Elemento elemento;

  @override
  State<ElementoDetailView> createState() => _ElementoDetailViewState();
}

class _ElementoDetailViewState extends State<ElementoDetailView> {
  bool _eliminando = false;
  bool _pagando = false;

  Future<void> _pagar() async {
    setState(() => _pagando = true);

    try {
      final funcion = FirebaseFunctions.instance.httpsCallable('crear_checkout');
      const clavePublica = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          clavePublica.startsWith('pk_test_')) {
        Stripe.publishableKey = clavePublica;
        Stripe.urlScheme = 'flutterstripe';
        await Stripe.instance.applySettings();
        final resultado = await funcion.call({'plataforma': 'android_nativo'});
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: resultado.data['clientSecret'] as String,
            merchantDisplayName: 'Proyecto 1',
            returnURL: 'flutterstripe://redirect',
          ),
        );
        await Stripe.instance.presentPaymentSheet();
        return;
      }
      final resultado = await funcion.call({
        'plataforma': !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? 'android'
            : 'web',
      });
      final url = Uri.parse(resultado.data['url'] as String);

      final abierto = await launchUrl(url, webOnlyWindowName: '_self');

      if (!abierto) {
        throw Exception('No se pudo abrir Stripe');
      }
    } on StripeException catch (error) {
      if (mounted && error.error.code != FailureCode.Canceled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo completar el pago')),
        );
      }
    } catch (error) {
      if (error is FirebaseFunctionsException) {
        debugPrint('Checkout: ${error.code} - ${error.message}');
      } else {
        debugPrint('Checkout: ${error.runtimeType}');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo iniciar el pago')),
        );
      }
    } finally {
      if (mounted) setState(() => _pagando = false);
    }
  }

  Future<void> _eliminar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar elemento'),
        content: Text(
          '¿Quieres eliminar «${widget.elemento.nombre}»? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    setState(() => _eliminando = true);
    try {
      await FirebaseFirestore.instance
          .collection('Elementos')
          .doc(widget.elemento.id)
          .delete();
      if (mounted) Navigator.pop(context, true);
    } on FirebaseException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'permission-denied'
                  ? 'Solo quien creó el elemento puede eliminarlo.'
                  : 'No se pudo eliminar (${error.code}).',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _eliminando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final elemento = widget.elemento;
    final soyPropietaria =
        FirebaseAuth.instance.currentUser?.uid == elemento.ownerUid &&
        elemento.ownerUid.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (elemento.fotoBase64 != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                base64Decode(elemento.fotoBase64!),
                height: 240,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            elemento.nombre,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text('Edad: ${elemento.edad}'),
          if (elemento.descripcion.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(elemento.descripcion),
            ),
          if (elemento.fechaCreacion != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Publicado: ${elemento.fechaCreacion!.toDate().toLocal()}',
              ),
            ),
          if (elemento.posicion != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Ubicación: ${elemento.posicion!.latitude.toStringAsFixed(5)}, ${elemento.posicion!.longitude.toStringAsFixed(5)}',
              ),
            ),
          if (elemento.posicion != null)
            TiempoWidget(
              latitud: elemento.posicion!.latitude,
              longitud: elemento.posicion!.longitude,
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pagando ? null : _pagar,
            icon: const Icon(Icons.payment),
            label: Text(_pagando ? 'Abriendo Stripe…' : 'Pagar 5 € de prueba'),
          ),
          if (soyPropietaria) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () async {
                final actualizado = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ElementoFormView(elemento: elemento),
                  ),
                );
                if (actualizado == true && context.mounted)
                  Navigator.pop(context, true);
              },
              icon: const Icon(Icons.edit),
              label: const Text('Editar'),
            ),
            OutlinedButton.icon(
              onPressed: _eliminando ? null : _eliminar,
              icon: const Icon(Icons.delete_outline),
              label: Text(_eliminando ? 'Eliminando…' : 'Eliminar'),
            ),
          ],
        ],
      ),
    );
  }
}
