// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Paleta única do app, inspirada no visual do Warp: fundo neutro escuro,
/// separadores finos, texto em tons de cinza e um único verde de destaque.
abstract final class AppColors {
  /// Fundo de todas as áreas (barras, painel lateral e código).
  static const background = Color(0xff18191c);

  /// Superfície levemente elevada: hover, código inline, avisos.
  static const surface = Color(0xff222428);

  /// Linhas divisórias e bordas.
  static const border = Color(0xff2a2c31);

  static const textPrimary = Color(0xffe4e4e7);
  static const textSecondary = Color(0xffa1a1aa);
  static const textMuted = Color(0xff63656d);

  /// Verde de destaque: etapa atual, trecho destacado, ação principal.
  static const accent = Color(0xff22c55e);
  static const accentFill = Color(0x1f22c55e);

  static const warning = Color(0xfff5a524);
  static const warningFill = Color(0x14f5a524);
  static const neutralFill = Color(0x14a1a1aa);
  static const error = Color(0xfff87171);
  static const errorFill = Color(0x14f87171);
}
