import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/body_repository.dart';

/// A private photo, fetched through the signed-in API client.
class PhotoImage extends StatefulWidget {
  const PhotoImage({super.key, required this.id, this.fit = BoxFit.cover});

  final int id;
  final BoxFit fit;

  @override
  State<PhotoImage> createState() => _PhotoImageState();
}

class _PhotoImageState extends State<PhotoImage> {
  late Future<Uint8List> _bytes = context.read<BodyRepository>().image(
    widget.id,
  );

  @override
  void didUpdateWidget(PhotoImage old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _bytes = context.read<BodyRepository>().image(widget.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null) {
          return Image.memory(bytes, fit: widget.fit, gaplessPlayback: true);
        }
        return ColoredBox(
          color: scheme.surfaceContainerHigh,
          child: Center(
            child: snapshot.hasError
                ? const Text('🙈')
                : const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
          ),
        );
      },
    );
  }
}
