// Photo d'identification du membre, ou ses initiales s'il n'en a pas.
// En mode modifiable (équipe), un appui ouvre l'appareil photo.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme.dart';
import '../core/config.dart';
import '../data/providers.dart';
import 'ui.dart';

class PhotoMembre extends ConsumerStatefulWidget {
  const PhotoMembre({
    super.key,
    required this.membreId,
    required this.nom,
    required this.aPhoto,
    this.taille = 48,
    this.statut,
    this.modifiable = false,
  });

  final String? membreId;
  final String nom;
  final bool aPhoto;
  final double taille;
  final Color? statut;
  final bool modifiable;

  @override
  ConsumerState<PhotoMembre> createState() => _PhotoMembreState();
}

class _PhotoMembreState extends ConsumerState<PhotoMembre> {
  late bool _aPhoto = widget.aPhoto;
  bool _envoi = false;

  Future<void> _prendre() async {
    final id = widget.membreId;
    if (id == null || _envoi) return;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 80,
      );
      if (image == null) return;
      setState(() => _envoi = true);
      await Depot.enregistrerPhoto(id, await image.readAsBytes(), type: image.mimeType);
      HapticFeedback.mediumImpact();
      ref.invalidate(photoMembreProvider(id));
      ref.invalidate(membresProvider);
      if (!mounted) return;
      setState(() => _aPhoto = true);
      afficherMessage(context, 'Photo enregistrée');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.taille;
    final id = widget.membreId;
    final octets = _aPhoto && id != null ? ref.watch(photoMembreProvider(id)).value : null;

    Widget visuel =
        octets != null
            ? ClipOval(child: Image.memory(octets, width: t, height: t, fit: BoxFit.cover, gaplessPlayback: true))
            : AvatarInitiales(widget.nom, taille: t);

    if (_envoi) {
      visuel = Stack(
        alignment: Alignment.center,
        children: [
          visuel,
          SizedBox(width: t * 0.4, height: t * 0.4, child: const CircularProgressIndicator(color: TF.lime)),
        ],
      );
    }

    return SizedBox(
      width: t,
      height: t,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (widget.modifiable)
            Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _prendre,
                child: Tooltip(message: _aPhoto ? 'Changer la photo' : 'Prendre la photo', child: visuel),
              ),
            )
          else
            visuel,
          if (widget.modifiable)
            Positioned(
              right: -2,
              top: -2,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: t * 0.15 + 4,
                  backgroundColor: _aPhoto ? TF.sureleve : TF.lime,
                  child: Icon(Icons.photo_camera_rounded, size: t * 0.15 + 2, color: _aPhoto ? TF.texte : TF.surLime),
                ),
              ),
            ),
          if (widget.statut != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: t * 0.3,
                height: t * 0.3,
                decoration: BoxDecoration(
                  color: widget.statut,
                  shape: BoxShape.circle,
                  border: Border.all(color: TF.carte, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
